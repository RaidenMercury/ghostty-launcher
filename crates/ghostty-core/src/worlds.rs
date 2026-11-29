use std::fs::{self, File};
use std::io::{self, Read};
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use serde::Serialize;
use zip::write::SimpleFileOptions;
use zip::ZipWriter;

use crate::instances::{is_valid_instance_id, InstanceManager};
use crate::security::acquire_instance_lock;

const MAX_WORLD_WALK_ENTRIES: usize = 50_000;
const MAX_SINGLE_WORLD_FILE_BYTES: u64 = 512 * 1024 * 1024;
const MAX_TOTAL_WORLD_ZIP_BYTES: u64 = 4 * 1024 * 1024 * 1024;
const MAX_ICON_BYTES: u64 = 2 * 1024 * 1024;

#[derive(Debug, Clone, Serialize)]
pub struct WorldInfo {
    pub folder_name: String,
    pub size_bytes: u64,
    pub last_played_epoch: u64,
    pub icon_url: Option<String>,
    pub has_level_dat: bool,
}

#[derive(Debug, Clone, Serialize)]
pub struct ScreenshotInfo {
    pub filename: String,
    pub file_url: String,
    pub file_path: String,
    pub size_bytes: u64,
    pub modified_epoch: u64,
}

#[derive(Debug, Clone, Serialize)]
pub struct SchematicInfo {
    pub filename: String,
    pub format: String,
    pub source_dir: String,
    pub file_path: String,
    pub size_bytes: u64,
    pub modified_epoch: u64,
}

#[derive(Debug, Clone, Serialize)]
pub struct DroppedImportItem {
    pub name: String,
    pub kind: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct DroppedImportResult {
    pub imported: Vec<DroppedImportItem>,
    pub skipped: Vec<DroppedImportItem>,
}

struct TempFileGuard {
    path: PathBuf,
    armed: bool,
}

impl TempFileGuard {
    fn new(path: PathBuf) -> Self {
        Self { path, armed: true }
    }

    fn disarm(&mut self) {
        self.armed = false;
    }
}

impl Drop for TempFileGuard {
    fn drop(&mut self) {
        if self.armed {
            let _ = fs::remove_file(&self.path);
        }
    }
}

fn validate_leaf_name(name: &str) -> Result<(), String> {
    if name.is_empty()
        || name == "."
        || name == ".."
        || name.contains('/')
        || name.contains('\\')
        || name.contains('\0')
    {
        return Err("Nombre de carpeta/archivo inválido".to_string());
    }
    Ok(())
}

fn system_time_to_epoch(t: SystemTime) -> u64 {
    t.duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

fn path_to_file_url(path: &Path) -> String {
    let s = path.to_string_lossy().replace('\\', "/");
    if s.starts_with('/') {
        format!("file://{s}")
    } else {
        format!("file:///{s}")
    }
}

/// Returns true if the Minecraft version supports `--quickPlaySingleplayer` (1.20+).
pub fn supports_quick_play_singleplayer(mc_version: &str) -> bool {
    let clean = mc_version.trim();
    if clean.is_empty() {
        return false;
    }
    let core = clean.split(['-', '+', ' ']).next().unwrap_or("");
    let mut parts = core.split('.');
    let Some(major_str) = parts.next() else {
        return false;
    };
    let Ok(major) = major_str.parse::<u32>() else {
        return false;
    };
    if major >= 2 {
        return true;
    }
    if major < 1 {
        return false;
    }
    let minor = parts
        .next()
        .and_then(|m| m.parse::<u32>().ok())
        .unwrap_or(0);
    minor >= 20
}

fn compute_dir_size_no_symlinks(root: &Path) -> u64 {
    let mut total: u64 = 0;
    let mut stack = vec![root.to_path_buf()];
    let mut visited = 0usize;

    while let Some(dir) = stack.pop() {
        let Ok(entries) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            visited += 1;
            if visited > MAX_WORLD_WALK_ENTRIES {
                return total;
            }
            let path = entry.path();
            let Ok(meta) = fs::symlink_metadata(&path) else {
                continue;
            };
            if meta.file_type().is_symlink() {
                continue;
            }
            if meta.is_dir() {
                stack.push(path);
            } else if meta.is_file() {
                total = total.saturating_add(meta.len());
            }
        }
    }
    total
}

/// Lists singleplayer worlds in `<instance_dir>/saves/`.
pub fn list_worlds_in_dir(instance_dir: &Path) -> Result<Vec<WorldInfo>, String> {
    let saves_dir = instance_dir.join("saves");
    if !saves_dir.exists() {
        return Ok(Vec::new());
    }
    let saves_meta = fs::symlink_metadata(&saves_dir).map_err(|e| e.to_string())?;
    if saves_meta.file_type().is_symlink() || !saves_meta.is_dir() {
        return Err("La carpeta saves no es un directorio válido".to_string());
    }

    let mut worlds = Vec::new();
    let entries = fs::read_dir(&saves_dir).map_err(|e| e.to_string())?;
    for entry in entries.flatten() {
        let path = entry.path();
        let Ok(meta) = fs::symlink_metadata(&path) else {
            continue;
        };
        if meta.file_type().is_symlink() || !meta.is_dir() {
            continue;
        }
        let folder_name = entry.file_name().to_string_lossy().to_string();
        if validate_leaf_name(&folder_name).is_err() {
            continue;
        }

        let level_dat = path.join("level.dat");
        let (has_level_dat, last_played_epoch) = match fs::symlink_metadata(&level_dat) {
            Ok(lm) if !lm.file_type().is_symlink() && lm.is_file() => (
                true,
                lm.modified().map(system_time_to_epoch).unwrap_or(0),
            ),
            _ => (
                false,
                meta.modified().map(system_time_to_epoch).unwrap_or(0),
            ),
        };

        let icon_path = path.join("icon.png");
        let icon_url = match fs::symlink_metadata(&icon_path) {
            Ok(im) if !im.file_type().is_symlink() && im.is_file() && im.len() <= MAX_ICON_BYTES => {
                Some(path_to_file_url(&icon_path))
            }
            _ => None,
        };

        let size_bytes = compute_dir_size_no_symlinks(&path);

        worlds.push(WorldInfo {
            folder_name,
            size_bytes,
            last_played_epoch,
            icon_url,
            has_level_dat,
        });
    }

    worlds.sort_by(|a, b| {
        b.last_played_epoch
            .cmp(&a.last_played_epoch)
            .then_with(|| a.folder_name.cmp(&b.folder_name))
    });
    Ok(worlds)
}

pub fn list_worlds(instance_id: &str) -> Result<Vec<WorldInfo>, String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    list_worlds_in_dir(&dir)
}

/// Atomically exports a world directory to `<instance_dir>/backups/worlds/<world>_<stamp>.zip`.
pub fn export_world_zip_in_dir(instance_dir: &Path, world_folder: &str) -> Result<PathBuf, String> {
    validate_leaf_name(world_folder)?;
    let saves_dir = instance_dir.join("saves");
    let world_dir = saves_dir.join(world_folder);

    let world_meta = fs::symlink_metadata(&world_dir)
        .map_err(|_| format!("El mundo '{}' no existe", world_folder))?;
    if world_meta.file_type().is_symlink() || !world_meta.is_dir() {
        return Err("El mundo seleccionado no es un directorio válido".to_string());
    }

    let backups_dir = instance_dir.join("backups").join("worlds");
    fs::create_dir_all(&backups_dir).map_err(|e| e.to_string())?;

    let safe_slug: String = world_folder
        .chars()
        .map(|c| if c.is_alphanumeric() || c == '-' || c == '_' { c } else { '_' })
        .collect();
    let stamp = chrono::Local::now().format("%Y%m%d-%H%M%S");
    let pid = std::process::id();
    let final_path = backups_dir.join(format!("{safe_slug}_{stamp}.zip"));
    let temp_path = backups_dir.join(format!(".{safe_slug}_{stamp}.{pid}.zip.tmp"));

    let mut guard = TempFileGuard::new(temp_path.clone());
    {
        let file = File::create(&temp_path).map_err(|e| e.to_string())?;
        let mut zip = ZipWriter::new(file);
        let options =
            SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated);

        let mut stack: Vec<(PathBuf, String)> = vec![(world_dir.clone(), world_folder.to_string())];
        let mut entry_count = 0usize;
        let mut total_bytes = 0u64;

        while let Some((cur_dir, rel_prefix)) = stack.pop() {
            let entries = fs::read_dir(&cur_dir).map_err(|e| e.to_string())?;
            for entry in entries.flatten() {
                entry_count += 1;
                if entry_count > MAX_WORLD_WALK_ENTRIES {
                    return Err("El mundo excede el límite máximo de archivos soportados".to_string());
                }
                let path = entry.path();
                let meta = match fs::symlink_metadata(&path) {
                    Ok(m) => m,
                    Err(_) => continue,
                };
                if meta.file_type().is_symlink() {
                    continue;
                }
                let leaf = entry.file_name().to_string_lossy().to_string();
                if validate_leaf_name(&leaf).is_err() {
                    continue;
                }
                let zip_rel = format!("{rel_prefix}/{leaf}");
                if meta.is_dir() {
                    stack.push((path, zip_rel));
                } else if meta.is_file() {
                    let len = meta.len();
                    if len > MAX_SINGLE_WORLD_FILE_BYTES {
                        return Err(format!("Archivo demasiado grande para exportar: {leaf}"));
                    }
                    total_bytes = total_bytes.saturating_add(len);
                    if total_bytes > MAX_TOTAL_WORLD_ZIP_BYTES {
                        return Err("El mundo supera el límite máximo de 4 GB para respaldo".to_string());
                    }
                    zip.start_file(&zip_rel, options).map_err(|e| e.to_string())?;
                    let f = File::open(&path).map_err(|e| e.to_string())?;
                    let mut limited = f.take(MAX_SINGLE_WORLD_FILE_BYTES + 1);
                    let copied = io::copy(&mut limited, &mut zip).map_err(|e| e.to_string())?;
                    if copied > MAX_SINGLE_WORLD_FILE_BYTES {
                        return Err(format!("Archivo creció durante el respaldo: {leaf}"));
                    }
                }
            }
        }

        let finished_file = zip.finish().map_err(|e| e.to_string())?;
        finished_file.sync_all().map_err(|e| e.to_string())?;
    }

    fs::rename(&temp_path, &final_path).map_err(|e| e.to_string())?;
    guard.disarm();
    Ok(final_path)
}

pub async fn export_world_zip(instance_id: &str, world_folder: &str) -> Result<PathBuf, String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let _lock = acquire_instance_lock(instance_id).await;
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    let world = world_folder.to_string();
    tokio::task::spawn_blocking(move || export_world_zip_in_dir(&dir, &world))
        .await
        .map_err(|e| format!("Error interno al exportar mundo: {e}"))?
}

fn is_supported_screenshot_name(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    lower.ends_with(".png") || lower.ends_with(".jpg") || lower.ends_with(".jpeg")
}

/// Lists screenshots in `<instance_dir>/screenshots/` sorted newest-first.
pub fn list_screenshots_in_dir(instance_dir: &Path) -> Result<Vec<ScreenshotInfo>, String> {
    let shots_dir = instance_dir.join("screenshots");
    if !shots_dir.exists() {
        return Ok(Vec::new());
    }
    let dir_meta = fs::symlink_metadata(&shots_dir).map_err(|e| e.to_string())?;
    if dir_meta.file_type().is_symlink() || !dir_meta.is_dir() {
        return Err("La carpeta screenshots no es un directorio válido".to_string());
    }

    let mut items = Vec::new();
    let entries = fs::read_dir(&shots_dir).map_err(|e| e.to_string())?;
    for entry in entries.flatten() {
        let path = entry.path();
        let Ok(meta) = fs::symlink_metadata(&path) else {
            continue;
        };
        if meta.file_type().is_symlink() || !meta.is_file() {
            continue;
        }
        let filename = entry.file_name().to_string_lossy().to_string();
        if validate_leaf_name(&filename).is_err() || !is_supported_screenshot_name(&filename) {
            continue;
        }
        let modified_epoch = meta.modified().map(system_time_to_epoch).unwrap_or(0);
        items.push(ScreenshotInfo {
            file_url: path_to_file_url(&path),
            file_path: path.to_string_lossy().to_string(),
            filename,
            size_bytes: meta.len(),
            modified_epoch,
        });
    }

    items.sort_by(|a, b| {
        b.modified_epoch
            .cmp(&a.modified_epoch)
            .then_with(|| b.filename.cmp(&a.filename))
    });
    Ok(items)
}

pub fn list_screenshots(instance_id: &str) -> Result<Vec<ScreenshotInfo>, String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    list_screenshots_in_dir(&dir)
}

pub fn delete_screenshot_in_dir(instance_dir: &Path, filename: &str) -> Result<(), String> {
    validate_leaf_name(filename)?;
    if !is_supported_screenshot_name(filename) {
        return Err("Tipo de archivo de captura no permitido".to_string());
    }
    let target = instance_dir.join("screenshots").join(filename);
    let meta = fs::symlink_metadata(&target).map_err(|e| e.to_string())?;
    if meta.file_type().is_symlink() || !meta.is_file() {
        return Err("Archivo de captura inválido".to_string());
    }
    fs::remove_file(&target).map_err(|e| e.to_string())
}

pub fn delete_screenshot(instance_id: &str, filename: &str) -> Result<(), String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    delete_screenshot_in_dir(&dir, filename)
}

const SCHEMATIC_MOD_KEYWORDS: &[&str] = &[
    "litematica",
    "worldedit",
    "axiom",
    "fastasyncworldedit",
    "fawe",
    "create-",
    "effortless",
    "structurize",
    "baritone",
];

fn schematic_format(name: &str) -> Option<&'static str> {
    let lower = name.to_ascii_lowercase();
    if lower.ends_with(".litematic") {
        Some("LITEMATIC")
    } else if lower.ends_with(".schem") {
        Some("SCHEM")
    } else if lower.ends_with(".schematic") {
        Some("SCHEMATIC")
    } else if lower.ends_with(".nbt") {
        Some("NBT")
    } else if lower.ends_with(".bp") {
        Some("AXIOM")
    } else {
        None
    }
}

/// Fast check: true if the instance has a known schematic-capable mod OR existing schematic files.
pub fn has_schematics_support_in_dir(instance_dir: &Path) -> bool {
    let mods_dir = instance_dir.join("mods");
    if let Ok(entries) = fs::read_dir(&mods_dir) {
        for entry in entries.flatten() {
            let name = entry.file_name().to_string_lossy().to_ascii_lowercase();
            if name.ends_with(".jar") && SCHEMATIC_MOD_KEYWORDS.iter().any(|kw| name.contains(kw)) {
                return true;
            }
        }
    }
    for rel in ["schematics", "config/worldedit/schematics"] {
        let dir = instance_dir.join(rel);
        if let Ok(entries) = fs::read_dir(&dir) {
            for entry in entries.flatten() {
                let name = entry.file_name().to_string_lossy().to_string();
                if schematic_format(&name).is_some() {
                    return true;
                }
            }
        }
    }
    false
}

pub fn has_schematics_support(instance_id: &str) -> bool {
    if !is_valid_instance_id(instance_id) {
        return false;
    }
    let Ok(dir) = InstanceManager::get_instance_dir(instance_id) else {
        return false;
    };
    has_schematics_support_in_dir(&dir)
}

pub fn list_schematics_in_dir(instance_dir: &Path) -> Result<Vec<SchematicInfo>, String> {
    let mut out = Vec::new();
    for rel in ["schematics", "config/worldedit/schematics"] {
        let dir = instance_dir.join(rel);
        if !dir.exists() {
            continue;
        }
        let Ok(dir_meta) = fs::symlink_metadata(&dir) else {
            continue;
        };
        if dir_meta.file_type().is_symlink() || !dir_meta.is_dir() {
            continue;
        }
        let Ok(entries) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let path = entry.path();
            let Ok(meta) = fs::symlink_metadata(&path) else {
                continue;
            };
            if meta.file_type().is_symlink() || !meta.is_file() {
                continue;
            }
            let filename = entry.file_name().to_string_lossy().to_string();
            if validate_leaf_name(&filename).is_err() {
                continue;
            }
            let Some(fmt) = schematic_format(&filename) else {
                continue;
            };
            out.push(SchematicInfo {
                filename,
                format: fmt.to_string(),
                source_dir: rel.to_string(),
                file_path: path.to_string_lossy().to_string(),
                size_bytes: meta.len(),
                modified_epoch: meta.modified().map(system_time_to_epoch).unwrap_or(0),
            });
        }
    }
    out.sort_by(|a, b| {
        b.modified_epoch
            .cmp(&a.modified_epoch)
            .then_with(|| a.filename.cmp(&b.filename))
    });
    Ok(out)
}

pub fn list_schematics(instance_id: &str) -> Result<Vec<SchematicInfo>, String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    list_schematics_in_dir(&dir)
}

pub fn import_schematic(instance_id: &str, src_path: &Path) -> Result<String, String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    const MAX_SCHEMATIC_BYTES: u64 = 64 * 1024 * 1024;
    let src_meta = fs::symlink_metadata(src_path).map_err(|e| e.to_string())?;
    if src_meta.file_type().is_symlink() || !src_meta.is_file() {
        return Err("Archivo schematic inválido".to_string());
    }
    if src_meta.len() > MAX_SCHEMATIC_BYTES {
        return Err(format!(
            "El archivo schematic excede el límite máximo permitido de 64 MiB ({} bytes)",
            src_meta.len()
        ));
    }
    let filename = src_path
        .file_name()
        .map(|n| n.to_string_lossy().to_string())
        .ok_or("Nombre de archivo inválido")?;
    validate_leaf_name(&filename)?;
    if schematic_format(&filename).is_none() {
        return Err("Formato no soportado (usa .litematic, .schem, .schematic, .nbt o .bp)".to_string());
    }
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    let target_dir = dir.join("schematics");
    fs::create_dir_all(&target_dir).map_err(|e| e.to_string())?;
    let dest = target_dir.join(&filename);
    let data = fs::read(src_path).map_err(|e| e.to_string())?;
    crate::security::atomic_write(&dest, &data, None)?;
    Ok(filename)
}

pub fn delete_schematic_in_dir(
    instance_dir: &Path,
    source_dir: &str,
    filename: &str,
) -> Result<(), String> {
    if source_dir != "schematics" && source_dir != "config/worldedit/schematics" {
        return Err("Carpeta de schematics no permitida".to_string());
    }
    validate_leaf_name(filename)?;
    if schematic_format(filename).is_none() {
        return Err("Tipo de archivo schematic no permitido".to_string());
    }
    let target = instance_dir.join(source_dir).join(filename);
    let meta = fs::symlink_metadata(&target).map_err(|e| e.to_string())?;
    if meta.file_type().is_symlink() || !meta.is_file() {
        return Err("Archivo schematic inválido".to_string());
    }
    fs::remove_file(&target).map_err(|e| e.to_string())
}

pub fn delete_schematic(
    instance_id: &str,
    source_dir: &str,
    filename: &str,
) -> Result<(), String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    delete_schematic_in_dir(&dir, source_dir, filename)
}

fn unique_dest_path(dir: &Path, name: &str) -> PathBuf {
    let candidate = dir.join(name);
    if !candidate.exists() {
        return candidate;
    }
    let stem = Path::new(name)
        .file_stem()
        .map(|s| s.to_string_lossy().to_string())
        .unwrap_or_else(|| name.to_string());
    let ext = Path::new(name)
        .extension()
        .map(|e| format!(".{}", e.to_string_lossy()))
        .unwrap_or_default();
    for idx in 2..=99 {
        let alt = dir.join(format!("{stem}-{idx}{ext}"));
        if !alt.exists() {
            return alt;
        }
    }
    dir.join(format!(
        "{stem}-{}{ext}",
        system_time_to_epoch(SystemTime::now())
    ))
}

fn copy_file_atomic(src: &Path, dest_dir: &Path, dest_name: &str) -> Result<String, String> {
    fs::create_dir_all(dest_dir).map_err(|e| e.to_string())?;
    let final_path = unique_dest_path(dest_dir, dest_name);
    let final_name = final_path
        .file_name()
        .map(|n| n.to_string_lossy().to_string())
        .unwrap_or_else(|| dest_name.to_string());
    let temp_path = dest_dir.join(format!(".{final_name}.{}.tmp", std::process::id()));
    let mut guard = TempFileGuard::new(temp_path.clone());
    {
        let mut reader = File::open(src).map_err(|e| e.to_string())?;
        let mut writer = File::create(&temp_path).map_err(|e| e.to_string())?;
        io::copy(&mut reader, &mut writer).map_err(|e| e.to_string())?;
        writer.sync_all().map_err(|e| e.to_string())?;
    }
    fs::rename(&temp_path, &final_path).map_err(|e| e.to_string())?;
    guard.disarm();
    Ok(final_name)
}

fn copy_dir_no_symlinks(src: &Path, dest: &Path) -> Result<(), String> {
    fs::create_dir_all(dest).map_err(|e| e.to_string())?;
    let mut stack = vec![(src.to_path_buf(), dest.to_path_buf())];
    let mut count = 0usize;
    let mut total_bytes = 0u64;

    while let Some((cur_src, cur_dst)) = stack.pop() {
        let entries = fs::read_dir(&cur_src).map_err(|e| e.to_string())?;
        for entry in entries.flatten() {
            count += 1;
            if count > MAX_WORLD_WALK_ENTRIES {
                return Err("La carpeta excede el límite máximo de archivos".to_string());
            }
            let sp = entry.path();
            let Ok(meta) = fs::symlink_metadata(&sp) else {
                continue;
            };
            if meta.file_type().is_symlink() {
                continue;
            }
            let leaf = entry.file_name().to_string_lossy().to_string();
            if validate_leaf_name(&leaf).is_err() {
                continue;
            }
            let dp = cur_dst.join(&leaf);
            if meta.is_dir() {
                fs::create_dir_all(&dp).map_err(|e| e.to_string())?;
                stack.push((sp, dp));
            } else if meta.is_file() {
                let len = meta.len();
                if len > MAX_SINGLE_WORLD_FILE_BYTES {
                    return Err(format!("Archivo demasiado grande: {leaf}"));
                }
                total_bytes = total_bytes.saturating_add(len);
                if total_bytes > MAX_TOTAL_WORLD_ZIP_BYTES {
                    return Err("La carpeta supera el límite máximo de 4 GB".to_string());
                }
                let mut r = File::open(&sp).map_err(|e| e.to_string())?;
                let mut w = File::create(&dp).map_err(|e| e.to_string())?;
                io::copy(&mut r, &mut w).map_err(|e| e.to_string())?;
            }
        }
    }
    Ok(())
}

fn classify_zip_kind(zip_path: &Path, preferred_kind: &str) -> Result<&'static str, String> {
    let file = File::open(zip_path).map_err(|e| e.to_string())?;
    let archive = zip::ZipArchive::new(file).map_err(|e| format!("ZIP inválido: {e}"))?;
    let mut has_shader = false;
    let mut has_pack_mcmeta = false;
    let mut level_dat_count = 0usize;
    let mut has_modpack_manifest = false;

    let limit = archive.len().min(MAX_WORLD_WALK_ENTRIES);
    for idx in 0..limit {
        let Some(name) = archive.name_for_index(idx) else {
            continue;
        };
        let norm = name.replace('\\', "/");
        let clean = norm.trim_start_matches("./").trim_start_matches('/');
        if clean.is_empty() || clean.starts_with("__MACOSX/") {
            continue;
        }
        let lower = clean.to_ascii_lowercase();
        let parts: Vec<&str> = lower.split('/').filter(|p| !p.is_empty()).collect();
        if parts.is_empty() {
            continue;
        }
        if parts.len() == 1 && (parts[0] == "modrinth.index.json" || parts[0] == "manifest.json") {
            has_modpack_manifest = true;
        }
        if (parts[0] == "shaders" || (parts.len() >= 2 && parts[1] == "shaders"))
            && (lower.ends_with(".fsh") || lower.ends_with(".vsh") || lower.ends_with(".glsl"))
        {
            has_shader = true;
        }
        if (parts.len() == 1 && parts[0] == "pack.mcmeta")
            || (parts.len() == 2 && parts[1] == "pack.mcmeta")
        {
            has_pack_mcmeta = true;
        }
        if (parts.len() == 1 && parts[0] == "level.dat")
            || (parts.len() == 2 && parts[1] == "level.dat")
        {
            level_dat_count += 1;
        }
    }

    if has_modpack_manifest {
        Ok("modpack")
    } else if has_shader {
        Ok("shaderpacks")
    } else if has_pack_mcmeta {
        Ok("resourcepacks")
    } else if level_dat_count == 1 {
        Ok("worlds")
    } else if preferred_kind == "shaderpacks" {
        Ok("shaderpacks")
    } else if preferred_kind == "resourcepacks" {
        Ok("resourcepacks")
    } else {
        Ok("unknown")
    }
}

fn extract_world_zip_to_saves(zip_path: &Path, saves_dir: &Path) -> Result<String, String> {
    fs::create_dir_all(saves_dir).map_err(|e| e.to_string())?;
    let file = File::open(zip_path).map_err(|e| e.to_string())?;
    let mut archive = zip::ZipArchive::new(file).map_err(|e| e.to_string())?;
    if archive.len() > MAX_WORLD_WALK_ENTRIES {
        return Err("El archivo ZIP de mundo tiene demasiadas entradas".to_string());
    }

    // Detect optional single top-level wrapper containing level.dat
    let mut wrapper_prefix: Option<String> = None;
    for idx in 0..archive.len() {
        if let Some(name) = archive.name_for_index(idx) {
            let clean = name.replace('\\', "/");
            let trimmed = clean.trim_start_matches("./").trim_start_matches('/');
            let parts: Vec<&str> = trimmed.split('/').filter(|p| !p.is_empty()).collect();
            if parts.len() == 2 && parts[1].eq_ignore_ascii_case("level.dat") {
                wrapper_prefix = Some(parts[0].to_string());
                break;
            }
        }
    }

    let raw_world_name = wrapper_prefix.clone().unwrap_or_else(|| {
        zip_path
            .file_stem()
            .map(|s| s.to_string_lossy().to_string())
            .unwrap_or_else(|| "ImportedWorld".to_string())
    });
    let safe_world_name: String = raw_world_name
        .chars()
        .map(|c| {
            if c.is_alphanumeric() || c == '-' || c == '_' || c == ' ' {
                c
            } else {
                '_'
            }
        })
        .collect::<String>()
        .trim()
        .to_string();
    let final_world_name = if safe_world_name.is_empty() {
        "ImportedWorld".to_string()
    } else {
        safe_world_name
    };
    let final_dest = unique_dest_path(saves_dir, &final_world_name);
    let final_leaf = final_dest
        .file_name()
        .map(|n| n.to_string_lossy().to_string())
        .unwrap_or_else(|| final_world_name.clone());

    let temp_dir = saves_dir.join(format!(".tmp_world_{}_{}", std::process::id(), final_leaf));
    if temp_dir.exists() {
        let _ = fs::remove_dir_all(&temp_dir);
    }
    fs::create_dir_all(&temp_dir).map_err(|e| e.to_string())?;

    let res = (|| -> Result<(), String> {
        let mut total_uncompressed = 0u64;
        for idx in 0..archive.len() {
            let mut entry = archive.by_index(idx).map_err(|e| e.to_string())?;
            if let Some(mode) = entry.unix_mode() {
                if (mode & 0o170000) == 0o120000 {
                    continue;
                }
            }
            let raw_name = entry.name().replace('\\', "/");
            let mut rel = raw_name.trim_start_matches("./").trim_start_matches('/');
            if rel.is_empty() || rel.starts_with("__MACOSX/") {
                continue;
            }
            if let Some(ref wrap) = wrapper_prefix {
                let prefix = format!("{wrap}/");
                if let Some(stripped) = rel.strip_prefix(&prefix) {
                    rel = stripped;
                }
            }
            if rel.is_empty() {
                continue;
            }
            let out = crate::security::safe_join(&temp_dir, rel)?;
            if entry.is_dir() {
                fs::create_dir_all(&out).map_err(|e| e.to_string())?;
            } else {
                if entry.size() > MAX_SINGLE_WORLD_FILE_BYTES {
                    return Err(format!("Entrada demasiado grande en ZIP: {rel}"));
                }
                total_uncompressed = total_uncompressed.saturating_add(entry.size());
                if total_uncompressed > MAX_TOTAL_WORLD_ZIP_BYTES {
                    return Err("El mundo comprimido supera el límite de 4 GB".to_string());
                }
                if let Some(parent) = out.parent() {
                    fs::create_dir_all(parent).map_err(|e| e.to_string())?;
                }
                let mut f = File::create(&out).map_err(|e| e.to_string())?;
                let mut limited = (&mut entry).take(MAX_SINGLE_WORLD_FILE_BYTES + 1);
                let copied = io::copy(&mut limited, &mut f).map_err(|e| e.to_string())?;
                if copied > MAX_SINGLE_WORLD_FILE_BYTES {
                    return Err(format!("Entrada excedió tamaño declarado: {rel}"));
                }
            }
        }
        Ok(())
    })();

    if let Err(e) = res {
        let _ = fs::remove_dir_all(&temp_dir);
        return Err(e);
    }
    fs::rename(&temp_dir, &final_dest).map_err(|e| {
        let _ = fs::remove_dir_all(&temp_dir);
        e.to_string()
    })?;
    Ok(final_leaf)
}

/// Auto-detects dropped files/folders and imports each into its corresponding instance folder.
pub fn import_dropped_paths_in_dir(
    instance_dir: &Path,
    paths: &[PathBuf],
    preferred_kind: &str,
) -> DroppedImportResult {
    let mut imported = Vec::new();
    let mut skipped = Vec::new();

    for src in paths.iter().take(25) {
        let name = src
            .file_name()
            .map(|n| n.to_string_lossy().to_string())
            .unwrap_or_else(|| "item".to_string());
        let Ok(meta) = fs::symlink_metadata(src) else {
            skipped.push(DroppedImportItem {
                name,
                kind: "no_encontrado".to_string(),
            });
            continue;
        };
        if meta.file_type().is_symlink() {
            skipped.push(DroppedImportItem {
                name,
                kind: "symlink_rechazado".to_string(),
            });
            continue;
        }
        if validate_leaf_name(&name).is_err() {
            skipped.push(DroppedImportItem {
                name,
                kind: "nombre_invalido".to_string(),
            });
            continue;
        }

        if meta.is_dir() {
            let level_dat = src.join("level.dat");
            if fs::symlink_metadata(&level_dat).is_ok_and(|m| !m.file_type().is_symlink() && m.is_file()) {
                let saves_dir = instance_dir.join("saves");
                let _ = fs::create_dir_all(&saves_dir);
                let final_dest = unique_dest_path(&saves_dir, &name);
                let final_leaf = final_dest
                    .file_name()
                    .map(|n| n.to_string_lossy().to_string())
                    .unwrap_or_else(|| name.clone());
                let temp_dir = saves_dir.join(format!(".tmp_dir_{}_{}", std::process::id(), final_leaf));
                match copy_dir_no_symlinks(src, &temp_dir).and_then(|()| {
                    fs::rename(&temp_dir, &final_dest).map_err(|e| e.to_string())
                }) {
                    Ok(()) => imported.push(DroppedImportItem {
                        name: final_leaf,
                        kind: "worlds".to_string(),
                    }),
                    Err(e) => {
                        let _ = fs::remove_dir_all(&temp_dir);
                        skipped.push(DroppedImportItem { name, kind: e });
                    }
                }
            } else {
                skipped.push(DroppedImportItem {
                    name,
                    kind: "carpeta_no_es_mundo".to_string(),
                });
            }
            continue;
        }

        if !meta.is_file() {
            continue;
        }

        let lower = name.to_ascii_lowercase();
        if lower.ends_with(".jar") {
            match copy_file_atomic(src, &instance_dir.join("mods"), &name) {
                Ok(n) => imported.push(DroppedImportItem {
                    name: n,
                    kind: "mods".to_string(),
                }),
                Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
            }
        } else if schematic_format(&name).is_some() {
            if meta.len() > 64 * 1024 * 1024 {
                skipped.push(DroppedImportItem {
                    name,
                    kind: "schematic_muy_grande".to_string(),
                });
                continue;
            }
            match copy_file_atomic(src, &instance_dir.join("schematics"), &name) {
                Ok(n) => imported.push(DroppedImportItem {
                    name: n,
                    kind: "schematics".to_string(),
                }),
                Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
            }
        } else if is_supported_screenshot_name(&name) {
            if meta.len() > 32 * 1024 * 1024 {
                skipped.push(DroppedImportItem {
                    name,
                    kind: "imagen_muy_grande".to_string(),
                });
                continue;
            }
            match copy_file_atomic(src, &instance_dir.join("screenshots"), &name) {
                Ok(n) => imported.push(DroppedImportItem {
                    name: n,
                    kind: "screenshots".to_string(),
                }),
                Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
            }
        } else if lower.ends_with(".zip") {
            match classify_zip_kind(src, preferred_kind) {
                Ok("shaderpacks") => match copy_file_atomic(src, &instance_dir.join("shaderpacks"), &name) {
                    Ok(n) => imported.push(DroppedImportItem {
                        name: n,
                        kind: "shaderpacks".to_string(),
                    }),
                    Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
                },
                Ok("resourcepacks") => match copy_file_atomic(src, &instance_dir.join("resourcepacks"), &name) {
                    Ok(n) => imported.push(DroppedImportItem {
                        name: n,
                        kind: "resourcepacks".to_string(),
                    }),
                    Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
                },
                Ok("worlds") => match extract_world_zip_to_saves(src, &instance_dir.join("saves")) {
                    Ok(n) => imported.push(DroppedImportItem {
                        name: n,
                        kind: "worlds".to_string(),
                    }),
                    Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
                },
                Ok("modpack") => skipped.push(DroppedImportItem {
                    name,
                    kind: "modpack_usar_importar".to_string(),
                }),
                Ok(other) => skipped.push(DroppedImportItem {
                    name,
                    kind: other.to_string(),
                }),
                Err(e) => skipped.push(DroppedImportItem { name, kind: e }),
            }
        } else {
            skipped.push(DroppedImportItem {
                name,
                kind: "formato_no_soportado".to_string(),
            });
        }
    }

    DroppedImportResult { imported, skipped }
}

pub async fn import_dropped_paths(
    instance_id: &str,
    paths: Vec<PathBuf>,
    preferred_kind: &str,
) -> Result<DroppedImportResult, String> {
    if !is_valid_instance_id(instance_id) {
        return Err("ID de instancia inválido".to_string());
    }
    let _lock = acquire_instance_lock(instance_id).await;
    let dir = InstanceManager::get_instance_dir(instance_id)?;
    let pref = preferred_kind.to_string();
    tokio::task::spawn_blocking(move || import_dropped_paths_in_dir(&dir, &paths, &pref))
        .await
        .map_err(|e| format!("Error interno al importar archivos: {e}"))
}

/// Copies or moves a world, shaderpack, resourcepack, or schematic between two instances.
pub fn transfer_content_between_dirs(
    src_dir: &Path,
    dst_dir: &Path,
    kind: &str,
    item_name: &str,
    move_item: bool,
) -> Result<String, String> {
    validate_leaf_name(item_name)?;
    match kind {
        "worlds" => {
            let src_world = src_dir.join("saves").join(item_name);
            let meta = fs::symlink_metadata(&src_world)
                .map_err(|_| format!("El mundo '{item_name}' no existe"))?;
            if meta.file_type().is_symlink() || !meta.is_dir() {
                return Err("El mundo origen no es válido".to_string());
            }
            let dst_saves = dst_dir.join("saves");
            fs::create_dir_all(&dst_saves).map_err(|e| e.to_string())?;
            let final_dest = unique_dest_path(&dst_saves, item_name);
            let final_leaf = final_dest
                .file_name()
                .map(|n| n.to_string_lossy().to_string())
                .unwrap_or_else(|| item_name.to_string());
            let temp_dir = dst_saves.join(format!(".tmp_xfer_{}_{}", std::process::id(), final_leaf));
            copy_dir_no_symlinks(&src_world, &temp_dir).inspect_err(|_| {
                let _ = fs::remove_dir_all(&temp_dir);
            })?;
            fs::rename(&temp_dir, &final_dest).map_err(|e| {
                let _ = fs::remove_dir_all(&temp_dir);
                e.to_string()
            })?;
            if move_item {
                fs::remove_dir_all(&src_world).map_err(|e| {
                    format!("Mundo copiado como '{final_leaf}', pero falló al borrar origen: {e}")
                })?;
            }
            Ok(final_leaf)
        }
        "shaderpacks" | "resourcepacks" | "schematics" => {
            if kind == "schematics" && !has_schematics_support_in_dir(dst_dir) {
                return Err(
                    "La instancia destino no tiene WorldEdit, Litematica u otro mod compatible con schematics."
                        .to_string(),
                );
            }
            let src_sub = if kind == "schematics" {
                let primary = src_dir.join("schematics").join(item_name);
                if primary.exists() {
                    primary
                } else {
                    src_dir.join("config/worldedit/schematics").join(item_name)
                }
            } else {
                src_dir.join(kind).join(item_name)
            };
            let meta = fs::symlink_metadata(&src_sub)
                .map_err(|_| format!("El archivo '{item_name}' no existe"))?;
            if meta.file_type().is_symlink() || !meta.is_file() {
                return Err("El archivo origen no es válido".to_string());
            }
            let dst_sub = dst_dir.join(kind);
            let final_name = copy_file_atomic(&src_sub, &dst_sub, item_name)?;
            if move_item {
                fs::remove_file(&src_sub).map_err(|e| {
                    format!("Archivo copiado como '{final_name}', pero falló al borrar origen: {e}")
                })?;
            }
            Ok(final_name)
        }
        _ => Err(format!("Tipo de contenido no soportado para transferir: {kind}")),
    }
}

pub async fn transfer_content(
    src_id: &str,
    dst_id: &str,
    kind: &str,
    item_name: &str,
    move_item: bool,
) -> Result<String, String> {
    if !is_valid_instance_id(src_id) || !is_valid_instance_id(dst_id) {
        return Err("ID de instancia inválido".to_string());
    }
    if src_id == dst_id {
        return Err("La instancia origen y destino son la misma".to_string());
    }
    // Canonical lock ordering prevents AB-BA deadlocks across concurrent transfers.
    let (first, second) = if src_id < dst_id {
        (src_id, dst_id)
    } else {
        (dst_id, src_id)
    };
    let _lock_a = acquire_instance_lock(first).await;
    let _lock_b = acquire_instance_lock(second).await;

    let src_dir = InstanceManager::get_instance_dir(src_id)?;
    let dst_dir = InstanceManager::get_instance_dir(dst_id)?;
    let k = kind.to_string();
    let item = item_name.to_string();
    tokio::task::spawn_blocking(move || {
        transfer_content_between_dirs(&src_dir, &dst_dir, &k, &item, move_item)
    })
    .await
    .map_err(|e| format!("Error interno transfiriendo contenido: {e}"))?
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quick_play_version_parser_handles_variants() {
        assert!(!supports_quick_play_singleplayer("1.19.4"));
        assert!(!supports_quick_play_singleplayer("1.16.5"));
        assert!(!supports_quick_play_singleplayer("1.8.9"));
        assert!(supports_quick_play_singleplayer("1.20"));
        assert!(supports_quick_play_singleplayer("1.20.1"));
        assert!(supports_quick_play_singleplayer("1.21.4"));
        assert!(supports_quick_play_singleplayer("1.21.11-rc1"));
        assert!(supports_quick_play_singleplayer("2.0.0"));
    }

    struct TestDir(PathBuf);
    impl Drop for TestDir {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }
    fn make_test_dir(tag: &str) -> TestDir {
        let p = std::env::temp_dir().join(format!(
            "ghostty_worlds_test_{}_{}_{}",
            tag,
            std::process::id(),
            system_time_to_epoch(SystemTime::now())
        ));
        let _ = fs::remove_dir_all(&p);
        fs::create_dir_all(&p).unwrap();
        TestDir(p)
    }

    #[test]
    fn list_and_export_worlds_skips_symlinks_and_writes_zip() {
        let tmp = make_test_dir("export");
        let world_dir = tmp.0.join("saves").join("Survival-One");
        fs::create_dir_all(&world_dir).unwrap();
        fs::write(world_dir.join("level.dat"), b"dummy-nbt").unwrap();
        fs::write(world_dir.join("icon.png"), b"png-bytes").unwrap();

        let listed = list_worlds_in_dir(&tmp.0).unwrap();
        assert_eq!(listed.len(), 1);
        assert_eq!(listed[0].folder_name, "Survival-One");
        assert!(listed[0].has_level_dat);
        assert!(listed[0].icon_url.is_some());

        let zip_path = export_world_zip_in_dir(&tmp.0, "Survival-One").unwrap();
        assert!(zip_path.exists());
        let file = File::open(&zip_path).unwrap();
        let mut archive = zip::ZipArchive::new(file).unwrap();
        assert!(archive.by_name("Survival-One/level.dat").is_ok());
        assert!(archive.by_name("Survival-One/icon.png").is_ok());
    }

    #[test]
    fn list_and_delete_screenshots_works_safely() {
        let tmp = make_test_dir("shots");
        let shots = tmp.0.join("screenshots");
        fs::create_dir_all(&shots).unwrap();
        fs::write(shots.join("2026-11-29_10.00.00.png"), b"img1").unwrap();
        fs::write(shots.join("notes.txt"), b"ignore").unwrap();

        let listed = list_screenshots_in_dir(&tmp.0).unwrap();
        assert_eq!(listed.len(), 1);
        assert_eq!(listed[0].filename, "2026-11-29_10.00.00.png");

        delete_screenshot_in_dir(&tmp.0, "2026-11-29_10.00.00.png").unwrap();
        assert!(list_screenshots_in_dir(&tmp.0).unwrap().is_empty());
        assert!(shots.join("notes.txt").exists());
    }

    #[test]
    fn schematics_detection_and_listing_works() {
        let tmp = make_test_dir("schem");
        assert!(!has_schematics_support_in_dir(&tmp.0));

        let mods = tmp.0.join("mods");
        fs::create_dir_all(&mods).unwrap();
        fs::write(mods.join("litematica-fabric-1.21.4.jar"), b"jar").unwrap();
        assert!(has_schematics_support_in_dir(&tmp.0));

        let schem_dir = tmp.0.join("schematics");
        fs::create_dir_all(&schem_dir).unwrap();
        fs::write(schem_dir.join("base.litematic"), b"litematic-bytes").unwrap();
        let we_dir = tmp.0.join("config/worldedit/schematics");
        fs::create_dir_all(&we_dir).unwrap();
        fs::write(we_dir.join("castle.schem"), b"schem-bytes").unwrap();

        let listed = list_schematics_in_dir(&tmp.0).unwrap();
        assert_eq!(listed.len(), 2);
        delete_schematic_in_dir(&tmp.0, "schematics", "base.litematic").unwrap();
        assert_eq!(list_schematics_in_dir(&tmp.0).unwrap().len(), 1);
    }

    #[test]
    fn smart_drop_and_cross_instance_transfer_work() {
        let src = make_test_dir("xfer_src");
        let dst_no_schem = make_test_dir("xfer_dst_no");
        let dst_with_schem = make_test_dir("xfer_dst_ok");
        fs::create_dir_all(dst_with_schem.0.join("mods")).unwrap();
        fs::write(
            dst_with_schem.0.join("mods").join("worldedit-fabric-7.3.jar"),
            b"jar",
        )
        .unwrap();

        // Create a shaderpack zip and a world zip in a staging folder
        let drop_stage = make_test_dir("drop_stage");
        let shader_zip = drop_stage.0.join("Complementary.zip");
        {
            let f = File::create(&shader_zip).unwrap();
            let mut zw = ZipWriter::new(f);
            zw.start_file("shaders/gbuffers_terrain.fsh", SimpleFileOptions::default())
                .unwrap();
            io::Write::write_all(&mut zw, b"void main(){}").unwrap();
            zw.finish().unwrap();
        }
        let mod_jar = drop_stage.0.join("sodium.jar");
        fs::write(&mod_jar, b"PK\x03\x04").unwrap();
        let schem_file = drop_stage.0.join("spawn.litematic");
        fs::write(&schem_file, b"schem").unwrap();

        let res = import_dropped_paths_in_dir(
            &src.0,
            &[shader_zip, mod_jar, schem_file],
            "mods",
        );
        assert_eq!(res.imported.len(), 3);
        assert!(src.0.join("shaderpacks").join("Complementary.zip").is_file());
        assert!(src.0.join("mods").join("sodium.jar").is_file());
        assert!(src.0.join("schematics").join("spawn.litematic").is_file());

        // Schematics transfer rejected when destination has no compatible mod
        assert!(transfer_content_between_dirs(
            &src.0,
            &dst_no_schem.0,
            "schematics",
            "spawn.litematic",
            false
        )
        .is_err());

        // Schematics move succeeds when destination has WorldEdit
        let moved = transfer_content_between_dirs(
            &src.0,
            &dst_with_schem.0,
            "schematics",
            "spawn.litematic",
            true,
        )
        .unwrap();
        assert_eq!(moved, "spawn.litematic");
        assert!(dst_with_schem
            .0
            .join("schematics")
            .join("spawn.litematic")
            .is_file());
        assert!(!src.0.join("schematics").join("spawn.litematic").exists());
    }
}
