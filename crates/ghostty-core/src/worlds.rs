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
}
