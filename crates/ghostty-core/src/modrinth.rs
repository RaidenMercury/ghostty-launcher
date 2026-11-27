use crate::instances::InstanceManager;
use crate::launcher::LauncherManager;
use crate::models::ModFileInfo;
use crate::modpack::{compute_file_sha1, compute_file_sha512, is_safe_rel_path};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::{HashMap, HashSet, VecDeque};
use std::fs::{self, File};
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex as StdMutex, OnceLock};
use tokio::sync::Mutex as TokioMutex;
use uuid::Uuid;
use zip::ZipArchive;

static INSTANCE_LOCKS: OnceLock<StdMutex<HashMap<String, Arc<TokioMutex<()>>>>> = OnceLock::new();

fn get_instance_lock(instance_id: &str) -> Arc<TokioMutex<()>> {
    let registry = INSTANCE_LOCKS.get_or_init(|| StdMutex::new(HashMap::new()));
    let mut map = registry.lock().unwrap();
    map.entry(instance_id.to_string())
        .or_insert_with(|| Arc::new(TokioMutex::new(())))
        .clone()
}

const MAX_MOD_FILE_SIZE: u64 = 350 * 1024 * 1024; // 350 MB
const MAX_METADATA_SIZE: u64 = 512 * 1024; // 512 KB
const MAX_DEPENDENCY_ITEMS: usize = 25;

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ModrinthSearchResponse {
    pub hits: Vec<ModrinthSearchHit>,
    pub offset: u32,
    pub limit: u32,
    pub total_hits: u32,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ModrinthSearchHit {
    pub project_id: String,
    pub project_type: String,
    pub slug: String,
    pub author: String,
    pub title: String,
    pub description: String,
    pub categories: Vec<String>,
    pub display_categories: Option<Vec<String>>,
    pub versions: Vec<String>,
    pub downloads: u64,
    pub follows: u64,
    pub icon_url: Option<String>,
    pub date_created: String,
    pub date_modified: String,
    pub latest_version: Option<String>,
    pub license: String,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ModrinthDependency {
    pub version_id: Option<String>,
    pub project_id: Option<String>,
    pub file_name: Option<String>,
    pub dependency_type: String,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ModrinthFile {
    pub url: String,
    pub filename: String,
    pub primary: bool,
    pub size: u64,
    #[serde(default)]
    pub hashes: HashMap<String, String>,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ModrinthVersion {
    pub id: String,
    pub project_id: String,
    pub name: String,
    pub version_number: String,
    pub game_versions: Vec<String>,
    pub loaders: Vec<String>,
    pub files: Vec<ModrinthFile>,
    #[serde(default)]
    pub dependencies: Vec<ModrinthDependency>,
    #[serde(default)]
    pub version_type: String,
    #[serde(default)]
    pub date_published: String,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ModrinthProject {
    pub id: String,
    pub slug: String,
    pub title: String,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ContentUpdateInfo {
    pub filename: String,
    pub project_id: String,
    pub current_version_id: Option<String>,
    pub current_version_number: Option<String>,
    pub latest_version_id: String,
    pub latest_version_number: String,
    pub latest_version_name: String,
    pub new_filename: String,
    pub date_published: String,
    #[serde(default)]
    pub pinned: bool,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ContentUpdateCheckResult {
    pub updates: Vec<ContentUpdateInfo>,
    pub unverified_files: Vec<String>,
    pub checked_count: usize,
    pub total_files: usize,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ContentUpdateApplyResult {
    pub updated_file: ModFileInfo,
    pub previous_filename: String,
    pub project_id: String,
    pub version_id: String,
    pub version_number: String,
    pub missing_dependencies: Vec<String>,
}

#[derive(Debug, Serialize, Deserialize, Default)]
struct InstalledModsManifest {
    #[serde(default)]
    pub mods: HashMap<String, InstalledModEntry>,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
struct InstalledModEntry {
    pub filename: String,
    pub version_id: Option<String>,
    #[serde(default)]
    pub pinned: bool,
}

pub struct ModrinthClient;

fn url_encode(input: &str) -> String {
    let mut out = String::with_capacity(input.len() * 2);
    for b in input.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char);
            }
            _ => {
                out.push_str(&format!("%{:02X}", b));
            }
        }
    }
    out
}

fn validate_modrinth_url(url: &str) -> Result<(), String> {
    if !url.starts_with("https://") {
        return Err("La URL de descarga debe usar HTTPS seguro".to_string());
    }
    let lower = url.to_lowercase();
    let is_trusted_cdn = lower.starts_with("https://cdn.modrinth.com/")
        || lower.starts_with("https://edge.modrinth.com/")
        || lower.starts_with("https://modrinth.com/");
    if !is_trusted_cdn {
        return Err("Dominio no permitido: solo se admiten servidores CDN oficiales de Modrinth".to_string());
    }
    Ok(())
}

fn is_system_identifier(id: &str) -> bool {
    let lower = id.to_lowercase();
    matches!(
        lower.as_str(),
        "minecraft" | "fabric" | "fabricloader" | "quilt_loader" | "forge" | "neoforge" | "java"
    )
}

fn extract_mod_ids_from_jar(path: &Path) -> Vec<String> {
    let mut ids = Vec::new();
    let file = match File::open(path) {
        Ok(f) => f,
        Err(_) => return ids,
    };
    let mut archive = match ZipArchive::new(file) {
        Ok(a) => a,
        Err(_) => return ids,
    };

    if let Ok(mut entry) = archive.by_name("fabric.mod.json") {
        let mut s = String::new();
        if entry.by_ref().take(MAX_METADATA_SIZE).read_to_string(&mut s).is_ok() {
            if let Ok(v) = serde_json::from_str::<Value>(&s) {
                if let Some(id) = v.get("id").and_then(|i| i.as_str()) {
                    let clean = id.trim();
                    if !clean.is_empty() && !is_system_identifier(clean) {
                        ids.push(clean.to_string());
                    }
                }
            }
        }
    }

    if let Ok(mut entry) = archive.by_name("quilt.mod.json") {
        let mut s = String::new();
        if entry.by_ref().take(MAX_METADATA_SIZE).read_to_string(&mut s).is_ok() {
            if let Ok(v) = serde_json::from_str::<Value>(&s) {
                if let Some(ql) = v.get("quilt_loader") {
                    if let Some(id) = ql.get("id").and_then(|i| i.as_str()) {
                        let clean = id.trim();
                        if !clean.is_empty() && !is_system_identifier(clean) {
                            ids.push(clean.to_string());
                        }
                    }
                }
            }
        }
    }

    if let Ok(mut entry) = archive.by_name("mcmod.info") {
        let mut s = String::new();
        if entry.by_ref().take(MAX_METADATA_SIZE).read_to_string(&mut s).is_ok() {
            if let Ok(v) = serde_json::from_str::<Value>(&s) {
                let list = if let Some(arr) = v.as_array() {
                    Some(arr)
                } else {
                    v.get("modList").and_then(|m| m.as_array())
                };
                if let Some(arr) = list {
                    for item in arr {
                        if let Some(mid) = item.get("modid").and_then(|m| m.as_str()) {
                            let clean = mid.trim();
                            if !clean.is_empty() && !is_system_identifier(clean) {
                                ids.push(clean.to_string());
                            }
                        }
                    }
                }
            }
        }
    }

    for name in &["META-INF/mods.toml", "META-INF/neoforge.mods.toml"] {
        if let Ok(mut entry) = archive.by_name(name) {
            let mut s = String::new();
            if entry.by_ref().take(MAX_METADATA_SIZE).read_to_string(&mut s).is_ok() {
                let mut in_mods = false;
                for line in s.lines() {
                    let trim = line.trim();
                    let clean_line = if let Some(idx) = trim.find('#') {
                        &trim[..idx]
                    } else {
                        trim
                    }.trim();
                    if clean_line.starts_with('[') {
                        if clean_line.starts_with("[[mods]]") || clean_line.starts_with("[mods]") {
                            in_mods = true;
                        } else {
                            in_mods = false;
                        }
                    } else if in_mods && clean_line.starts_with("modId") {
                        if let Some(val) = clean_line.split('=').nth(1) {
                            let clean = val.trim().trim_matches('"').trim_matches('\'').trim();
                            if !clean.is_empty() && !is_system_identifier(clean) {
                                ids.push(clean.to_string());
                            }
                        }
                    }
                }
            }
        }
    }

    ids.sort();
    ids.dedup();
    ids
}

fn validate_version_compatibility(
    ver: &ModrinthVersion,
    loader: &str,
    mc_version: &str,
) -> Result<(), String> {
    if !mc_version.is_empty() && mc_version != "all" {
        let exact = ver.game_versions.iter().any(|v| v == mc_version);
        let series_match = if !exact {
            let parts: Vec<&str> = mc_version.split('.').collect();
            if parts.len() >= 2 {
                let prefix = format!("{}.{}", parts[0], parts[1]);
                let prefix_dot = format!("{prefix}.");
                ver.game_versions
                    .iter()
                    .any(|v| v == &prefix || v.starts_with(&prefix_dot))
            } else {
                false
            }
        } else {
            true
        };
        if !series_match {
            return Err(format!(
                "La versión {} no es compatible con Minecraft {}",
                ver.version_number, mc_version
            ));
        }
    }
    if !loader.is_empty() && loader != "vanilla" && loader != "all" {
        let is_loader_match = ver.loaders.iter().any(|l| {
            l.eq_ignore_ascii_case(loader)
                || l.eq_ignore_ascii_case("minecraft")
                || l.eq_ignore_ascii_case("datapack")
                || (loader == "quilt" && l.eq_ignore_ascii_case("fabric"))
                || (loader == "fabric" && l.eq_ignore_ascii_case("quilt"))
        });
        if !is_loader_match {
            return Err(format!(
                "La versión {} no es compatible con el cargador {}",
                ver.version_number, loader
            ));
        }
    }
    Ok(())
}

fn sort_versions_by_stability_and_date(vers: &mut [ModrinthVersion]) {
    vers.sort_by(|a, b| {
        let type_score = |v: &ModrinthVersion| match v.version_type.as_str() {
            "release" => 3,
            "beta" => 2,
            "alpha" => 1,
            _ => 0,
        };
        type_score(b)
            .cmp(&type_score(a))
            .then_with(|| b.date_published.cmp(&a.date_published))
    });
}

fn safe_replace_file(src: &Path, dest: &Path) -> Result<(), std::io::Error> {
    if dest.exists() {
        let bak = dest.with_extension(format!("bak.{}", Uuid::new_v4()));
        fs::rename(dest, &bak)?;
        if let Err(e) = fs::rename(src, dest) {
            let _ = fs::rename(&bak, dest);
            return Err(e);
        }
        let _ = fs::remove_file(bak);
        Ok(())
    } else {
        fs::rename(src, dest)
    }
}

fn load_and_prune_manifest(mods_dir: &Path) -> (InstalledModsManifest, HashMap<String, InstalledModEntry>) {
    let manifest_path = mods_dir.join(".ghostty-mods.json");
    let mut manifest: InstalledModsManifest = fs::read_to_string(&manifest_path)
        .ok()
        .and_then(|c| serde_json::from_str(&c).ok())
        .unwrap_or_default();

    manifest.mods.retain(|_, entry| {
        let p = Path::new(&entry.filename);
        is_safe_rel_path(p) && mods_dir.join(p).is_file()
    });

    let mut seen_files: HashMap<String, String> = HashMap::new();
    let mut duplicates = Vec::new();
    for (pid, entry) in &manifest.mods {
        if let Some(prev_pid) = seen_files.insert(entry.filename.clone(), pid.clone()) {
            duplicates.push(prev_pid);
        }
    }
    for dup in duplicates {
        manifest.mods.remove(&dup);
    }

    let manifest_mods = manifest.mods.clone();
    (manifest, manifest_mods)
}

fn collect_installed_identifiers(
    mods_dir: &Path,
) -> (
    HashSet<String>,
    HashMap<String, String>,
    HashMap<String, InstalledModEntry>,
) {
    let mut installed_project_ids = HashSet::new();
    let mut installed_mod_map = HashMap::new();

    let (_manifest, manifest_mods) = load_and_prune_manifest(mods_dir);
    for proj_id in manifest_mods.keys() {
        installed_project_ids.insert(proj_id.clone());
    }

    if let Ok(entries) = fs::read_dir(mods_dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if path.is_file() {
                let name = entry.file_name().to_string_lossy().to_string();
                if name.ends_with(".jar") || name.ends_with(".jar.disabled") {
                    for mid in extract_mod_ids_from_jar(&path) {
                        installed_mod_map.insert(mid, name.clone());
                    }
                }
            }
        }
    }

    (installed_project_ids, installed_mod_map, manifest_mods)
}

impl ModrinthClient {
    fn get_http_client() -> Result<reqwest::Client, String> {
        static CLIENT: std::sync::OnceLock<reqwest::Client> = std::sync::OnceLock::new();
        Ok(CLIENT
            .get_or_init(|| {
                reqwest::Client::builder()
                    .user_agent("GhosttyLauncher/0.1.0 (github.com/ghostty-launcher)")
                    .connect_timeout(std::time::Duration::from_secs(15))
                    .pool_max_idle_per_host(6)
                    .redirect(reqwest::redirect::Policy::custom(|attempt| {
                        if attempt.previous().len() >= 3 {
                            attempt.error("Demasiadas redirecciones")
                        } else {
                            let next_url = attempt.url().as_str();
                            if validate_modrinth_url(next_url).is_ok() {
                                attempt.follow()
                            } else {
                                attempt.error("Redirección a host no confiable rechazada")
                            }
                        }
                    }))
                    .build()
                    .unwrap_or_else(|_| reqwest::Client::new())
            })
            .clone())
    }

    pub async fn search_mods(
        query: &str,
        loader: Option<&str>,
        mc_version: Option<&str>,
        project_type: Option<&str>,
        limit: u32,
        offset: u32,
        index: Option<&str>,
    ) -> Result<ModrinthSearchResponse, String> {
        let client = Self::get_http_client()?;

        let p_type = project_type.unwrap_or("mod");
        let mut facets = vec![vec![format!("project_type:{}", p_type)]];

        if let Some(l) = loader {
            if !l.is_empty() && l != "vanilla" && l != "all" && (p_type == "mod" || p_type == "modpack") {
                facets.push(vec![format!("categories:{}", l.to_lowercase())]);
            }
        }
        if let Some(v) = mc_version {
            if !v.is_empty() && v != "all" {
                facets.push(vec![format!("versions:{}", v)]);
            }
        }

        let facets_json = serde_json::to_string(&facets).map_err(|e| e.to_string())?;
        let sort_index = index.unwrap_or("downloads");

        let url = format!(
            "https://api.modrinth.com/v2/search?query={}&facets={}&limit={}&offset={}&index={}",
            url_encode(query),
            url_encode(&facets_json),
            limit,
            offset,
            url_encode(sort_index)
        );

        let res = client
            .get(&url)
            .send()
            .await
            .map_err(|e| format!("Error conectando a Modrinth: {}", e))?;

        if !res.status().is_success() {
            return Err(format!("Modrinth API devolvió estado: {}", res.status()));
        }

        let data: ModrinthSearchResponse = res
            .json()
            .await
            .map_err(|e| format!("Error parseando respuesta de Modrinth: {}", e))?;

        Ok(data)
    }

    pub async fn get_project_versions(
        project_id: &str,
        loader: Option<&str>,
        mc_version: Option<&str>,
    ) -> Result<Vec<ModrinthVersion>, String> {
        let client = Self::get_http_client()?;
        let mut url = format!("https://api.modrinth.com/v2/project/{}/version", url_encode(project_id));

        let mut params = Vec::new();
        if let Some(l) = loader {
            if !l.is_empty() && l != "vanilla" {
                let loaders_json = serde_json::to_string(&vec![l.to_lowercase()]).unwrap();
                params.push(format!("loaders={}", url_encode(&loaders_json)));
            }
        }
        if let Some(v) = mc_version {
            if !v.is_empty() {
                let vers_json = serde_json::to_string(&vec![v]).unwrap();
                params.push(format!("game_versions={}", url_encode(&vers_json)));
            }
        }

        if !params.is_empty() {
            url = format!("{}?{}", url, params.join("&"));
        }

        let res = client
            .get(&url)
            .send()
            .await
            .map_err(|e| format!("Error obteniendo versiones de Modrinth: {}", e))?;

        if !res.status().is_success() {
            return Err(format!("Modrinth API versiones devolvió estado: {}", res.status()));
        }

        let versions: Vec<ModrinthVersion> = res
            .json()
            .await
            .map_err(|e| format!("Error leyendo versiones: {}", e))?;

        Ok(versions)
    }

    pub async fn get_project(project_id: &str) -> Result<ModrinthProject, String> {
        let client = Self::get_http_client()?;
        let url = format!("https://api.modrinth.com/v2/project/{}", url_encode(project_id));
        let res = client
            .get(&url)
            .send()
            .await
            .map_err(|e| format!("Error consultando proyecto {}: {}", project_id, e))?;

        if !res.status().is_success() {
            return Err(format!("Modrinth API proyecto {} devolvió estado: {}", project_id, res.status()));
        }

        res.json::<ModrinthProject>()
            .await
            .map_err(|e| format!("Error parseando proyecto de Modrinth: {}", e))
    }

    pub async fn get_version(version_id: &str) -> Result<ModrinthVersion, String> {
        let client = Self::get_http_client()?;
        let url = format!("https://api.modrinth.com/v2/version/{}", url_encode(version_id));
        let res = client
            .get(&url)
            .send()
            .await
            .map_err(|e| format!("Error consultando versión {}: {}", version_id, e))?;

        if !res.status().is_success() {
            return Err(format!("Modrinth API versión {} devolvió estado: {}", version_id, res.status()));
        }

        let ver: ModrinthVersion = res
            .json()
            .await
            .map_err(|e| format!("Error parseando versión de Modrinth: {}", e))?;

        Ok(ver)
    }

    async fn download_file_to(
        client: &reqwest::Client,
        url: &str,
        dest_path: &Path,
        expected_size: u64,
        expected_hashes: &HashMap<String, String>,
    ) -> Result<u64, String> {
        validate_modrinth_url(url)?;

        let mut res = client
            .get(url)
            .send()
            .await
            .map_err(|e| format!("Fallo al descargar {}: {}", url, e))?;

        if !res.status().is_success() {
            return Err(format!("HTTP {} al descargar {}", res.status(), url));
        }

        let part_path = dest_path.with_extension(format!("part.{}", Uuid::new_v4()));
        let mut out_file = File::create(&part_path).map_err(|e| e.to_string())?;

        let has_hash = expected_hashes.contains_key("sha512") || expected_hashes.contains_key("sha1");
        let mut downloaded_bytes = 0u64;
        let size_limit = if expected_size > 0 && !has_hash {
            expected_size
        } else if expected_size > 0 {
            expected_size.saturating_add(2 * 1024 * 1024)
        } else {
            MAX_MOD_FILE_SIZE
        };

        while let Some(chunk_bytes) = res.chunk().await.map_err(|e| e.to_string())? {
            downloaded_bytes = downloaded_bytes.saturating_add(chunk_bytes.len() as u64);
            if downloaded_bytes > size_limit || downloaded_bytes > MAX_MOD_FILE_SIZE {
                let _ = fs::remove_file(&part_path);
                return Err(format!("Descarga excedió el límite de tamaño permitido para {}", url));
            }
            out_file.write_all(&chunk_bytes).map_err(|e| e.to_string())?;
        }
        out_file.flush().map_err(|e| e.to_string())?;

        if let Some(sha512) = expected_hashes.get("sha512") {
            let actual = compute_file_sha512(&part_path).ok_or_else(|| {
                let _ = fs::remove_file(&part_path);
                format!("No se pudo calcular hash SHA-512 para {}", url)
            })?;
            if !actual.eq_ignore_ascii_case(sha512) {
                let _ = fs::remove_file(&part_path);
                return Err(format!("Integridad fallida SHA-512 para {}", url));
            }
        } else if let Some(sha1) = expected_hashes.get("sha1") {
            let actual = compute_file_sha1(&part_path).ok_or_else(|| {
                let _ = fs::remove_file(&part_path);
                format!("No se pudo calcular hash SHA-1 para {}", url)
            })?;
            if !actual.eq_ignore_ascii_case(sha1) {
                let _ = fs::remove_file(&part_path);
                return Err(format!("Integridad fallida SHA-1 para {}", url));
            }
        } else if expected_size > 0 {
            if downloaded_bytes != expected_size {
                let _ = fs::remove_file(&part_path);
                return Err(format!(
                    "Tamaño inconsistente para {}: esperado {}, recibido {}",
                    url, expected_size, downloaded_bytes
                ));
            }
        } else {
            let _ = fs::remove_file(&part_path);
            return Err(format!("Metadatos de integridad ausentes: se requiere SHA-512 o SHA-1 para {}", url));
        }

        fs::rename(&part_path, dest_path).map_err(|e| {
            let _ = fs::remove_file(&part_path);
            format!("Error guardando archivo {}: {}", dest_path.display(), e)
        })?;

        Ok(downloaded_bytes)
    }

    pub async fn install_mod_file(
        instance_id: &str,
        download_url: &str,
        filename: &str,
        version_id: Option<&str>,
    ) -> Result<ModFileInfo, String> {
        let clean_filename = filename.trim();
        let rel_path = Path::new(clean_filename);
        if !is_safe_rel_path(rel_path) {
            return Err(format!("Nombre de archivo inválido o peligroso: {}", filename));
        }

        let instance_lock = get_instance_lock(instance_id);
        let _guard = instance_lock.lock().await;

        let instances = LauncherManager::load_instances()?;
        let instance = instances
            .iter()
            .find(|i| i.id == instance_id)
            .ok_or_else(|| format!("Estancia con ID {} no encontrada", instance_id))?;

        let loader = instance.loader.to_lowercase();
        let mc_version = instance.mc_version.clone();

        let client = Self::get_http_client()?;
        let mods_dir = InstanceManager::get_mods_dir(instance_id)?;
        let staging_dir = mods_dir.join(format!(".staging_{}", Uuid::new_v4()));
        fs::create_dir_all(&staging_dir).map_err(|e| e.to_string())?;

        let (mut installed_project_ids, installed_mod_map, manifest_mods) =
            collect_installed_identifiers(&mods_dir);

        let resolved_vid = version_id.map(String::from).or_else(|| {
            let parts: Vec<&str> = download_url.split("/versions/").collect();
            if parts.len() > 1 {
                parts[1].split('/').next().map(String::from)
            } else {
                None
            }
        });

        let mut root_hashes = HashMap::new();
        let mut root_size = 0u64;
        let mut root_project_id: Option<String> = None;
        let mut dependencies_to_fetch: Vec<ModrinthDependency> = Vec::new();

        if let Some(ref vid) = resolved_vid {
            let ver = Self::get_version(vid).await.map_err(|e| {
                let _ = fs::remove_dir_all(&staging_dir);
                format!("Fallo consultando versión raíz {}: {}", vid, e)
            })?;

            validate_version_compatibility(&ver, &loader, &mc_version).map_err(|e| {
                let _ = fs::remove_dir_all(&staging_dir);
                e
            })?;

            root_project_id = Some(ver.project_id.clone());
            installed_project_ids.insert(ver.project_id.clone());

            let primary_file = ver
                .files
                .iter()
                .find(|f| f.filename == clean_filename)
                .or_else(|| ver.files.iter().find(|f| f.primary))
                .or_else(|| ver.files.first())
                .ok_or_else(|| {
                    let _ = fs::remove_dir_all(&staging_dir);
                    format!("No se encontraron archivos en la versión {}", vid)
                })?;

            root_hashes = primary_file.hashes.clone();
            root_size = primary_file.size;

            for dep in ver.dependencies {
                if dep.dependency_type == "required" {
                    dependencies_to_fetch.push(dep);
                }
            }
        }

        let root_existing_path = mods_dir.join(clean_filename);
        if let Ok(entries) = fs::read_dir(&mods_dir) {
            for entry in entries.flatten() {
                let name = entry.file_name().to_string_lossy().to_string();
                if name.eq_ignore_ascii_case(clean_filename) && name != clean_filename {
                    let is_own_old_file = root_project_id
                        .as_ref()
                        .and_then(|r_pid| manifest_mods.get(r_pid).map(|e| e.filename == name))
                        .unwrap_or(false);
                    if !is_own_old_file {
                        let _ = fs::remove_dir_all(&staging_dir);
                        return Err(format!(
                            "Colisión de nombres de archivo case-insensitive: '{}' colisiona con '{}' existente en disco",
                            clean_filename, name
                        ));
                    }
                }
            }
        }

        if root_existing_path.exists() {
            let existing_owners: Vec<&String> = manifest_mods
                .iter()
                .filter(|(_, entry)| entry.filename == clean_filename)
                .map(|(pid, _)| pid)
                .collect();

            if !existing_owners.is_empty() {
                if let Some(ref r_pid) = root_project_id {
                    if existing_owners.len() > 1 || existing_owners[0] != r_pid {
                        let _ = fs::remove_dir_all(&staging_dir);
                        return Err(format!(
                            "Colisión de nombres de archivo: '{}' ya pertenece a otro proyecto mod instalado ({:?})",
                            clean_filename, existing_owners
                        ));
                    }
                } else {
                    let _ = fs::remove_dir_all(&staging_dir);
                    return Err(format!(
                        "Colisión de nombres de archivo: '{}' ya pertenece a un mod registrado en el manifiesto",
                        clean_filename
                    ));
                }
            } else {
                let mut matches = false;
                if let Some(sha512) = root_hashes.get("sha512") {
                    if let Some(actual) = compute_file_sha512(&root_existing_path) {
                        if actual.eq_ignore_ascii_case(sha512) {
                            matches = true;
                        }
                    }
                } else if let Some(sha1) = root_hashes.get("sha1") {
                    if let Some(actual) = compute_file_sha1(&root_existing_path) {
                        if actual.eq_ignore_ascii_case(sha1) {
                            matches = true;
                        }
                    }
                }
                if !matches {
                    let _ = fs::remove_dir_all(&staging_dir);
                    return Err(format!(
                        "Colisión de nombres de archivo: '{}' ya existe en mods y no coincide con el mod a instalar",
                        clean_filename
                    ));
                }
            }
        }

        let mut staged_filenames: HashSet<String> = HashSet::new();
        staged_filenames.insert(clean_filename.to_lowercase());

        let mut files_to_download: Vec<(String, String, ModrinthFile)> = Vec::new();
        // Priorizar dependencias con versión fijada (version_id: Some) sobre versiones flotantes
        dependencies_to_fetch.sort_by_key(|d| if d.version_id.is_some() { 0 } else { 1 });
        let mut queue: VecDeque<ModrinthDependency> = VecDeque::from(dependencies_to_fetch);
        // visited_projects guarda (version_id, is_pinned)
        let mut visited_projects: HashMap<String, (String, bool)> = HashMap::new();
        if let (Some(ref r_pid), Some(ref r_vid)) = (&root_project_id, &resolved_vid) {
            visited_projects.insert(r_pid.clone(), (r_vid.clone(), true));
        }

        let mut installed_records: Vec<(String, String, Option<String>)> = Vec::new();
        if let Some(r_pid) = root_project_id.clone() {
            installed_records.push((r_pid, clean_filename.to_string(), resolved_vid.clone()));
        }

        let mut items_processed = 0;
        while let Some(dep) = queue.pop_front() {
            items_processed += 1;
            if items_processed > MAX_DEPENDENCY_ITEMS {
                let _ = fs::remove_dir_all(&staging_dir);
                return Err(format!(
                    "Se excedió el límite máximo de dependencias recursivas ({})",
                    MAX_DEPENDENCY_ITEMS
                ));
            }

            if dep.dependency_type != "required" {
                continue;
            }

            let pid_opt = dep.project_id.clone();
            if let Some(ref pid) = pid_opt {
                if let Some((selected_vid, is_pinned)) = visited_projects.get(pid).cloned() {
                    if let Some(ref req_vid) = dep.version_id {
                        if &selected_vid != req_vid {
                            if !is_pinned {
                                // Reemplazar la versión flotante elegida anteriormente por la versión fijada requerida
                                files_to_download.retain(|(p, _, _)| p != pid);
                                installed_records.retain(|(p, _, _)| p != pid);
                            } else {
                                let _ = fs::remove_dir_all(&staging_dir);
                                return Err(format!(
                                    "Conflicto de versiones: el proyecto {} requiere la versión {}, pero ya se seleccionó la versión {}",
                                    pid, req_vid, selected_vid
                                ));
                            }
                        } else {
                            continue;
                        }
                    } else {
                        // Requerimiento flotante ya satisfecho
                        continue;
                    }
                }
            }

            let dep_ver = if let Some(ref d_vid) = dep.version_id {
                let ver = Self::get_version(d_vid).await.map_err(|e| {
                    let _ = fs::remove_dir_all(&staging_dir);
                    format!("No se pudo resolver la dependencia requerida (versión {}): {}", d_vid, e)
                })?;
                validate_version_compatibility(&ver, &loader, &mc_version).map_err(|e| {
                    let _ = fs::remove_dir_all(&staging_dir);
                    e
                })?;
                if let Some(ref pid) = dep.project_id {
                    if pid != &ver.project_id {
                        let _ = fs::remove_dir_all(&staging_dir);
                        return Err(format!(
                            "Incoherencia en metadatos de dependencia: project_id '{}' no coincide con versión '{}' ('{}')",
                            pid, d_vid, ver.project_id
                        ));
                    }
                }
                ver
            } else if let Some(ref pid) = dep.project_id {
                // 1. Intentar con loader específico y mc_version exacta
                let mut vers = Self::get_project_versions(pid, Some(&loader), Some(&mc_version))
                    .await
                    .unwrap_or_default();
                sort_versions_by_stability_and_date(&mut vers);

                // 2. Si no hay versiones, probar sin filtro de loader (para mods universales, datapacks o agnósticos)
                if vers.is_empty() {
                    let unloader_vers = Self::get_project_versions(pid, None, Some(&mc_version))
                        .await
                        .unwrap_or_default();
                    vers = unloader_vers
                        .into_iter()
                        .filter(|v| {
                            v.loaders.iter().any(|l| {
                                l.eq_ignore_ascii_case(&loader)
                                    || l.eq_ignore_ascii_case("minecraft")
                                    || l.eq_ignore_ascii_case("datapack")
                                    || (loader == "fabric" && l.eq_ignore_ascii_case("quilt"))
                                    || (loader == "quilt" && l.eq_ignore_ascii_case("fabric"))
                            })
                        })
                        .collect();
                    sort_versions_by_stability_and_date(&mut vers);
                }

                // 3. Si aún no hay versiones, buscar en toda la serie de la versión de MC (e.g. serie 1.21 para 1.21.11)
                if vers.is_empty() {
                    let all_vers = Self::get_project_versions(pid, None, None)
                        .await
                        .unwrap_or_default();
                    let parts: Vec<&str> = mc_version.split('.').collect();
                    let prefix = if parts.len() >= 2 {
                        format!("{}.{}", parts[0], parts[1])
                    } else {
                        mc_version.clone()
                    };
                    let prefix_dot = format!("{prefix}.");

                    vers = all_vers
                        .into_iter()
                        .filter(|v| {
                            let mc_ok = v
                                .game_versions
                                .iter()
                                .any(|gv| gv == &mc_version || gv == &prefix || gv.starts_with(&prefix_dot));
                            let loader_ok = v.loaders.iter().any(|l| {
                                l.eq_ignore_ascii_case(&loader)
                                    || l.eq_ignore_ascii_case("minecraft")
                                    || l.eq_ignore_ascii_case("datapack")
                                    || (loader == "fabric" && l.eq_ignore_ascii_case("quilt"))
                                    || (loader == "quilt" && l.eq_ignore_ascii_case("fabric"))
                            });
                            mc_ok && loader_ok
                        })
                        .collect();
                    sort_versions_by_stability_and_date(&mut vers);
                }

                vers.into_iter().next().ok_or_else(|| {
                    let _ = fs::remove_dir_all(&staging_dir);
                    format!(
                        "No existe versión compatible de la dependencia {} para {} en Minecraft {}",
                        pid, loader, mc_version
                    )
                })?
            } else {
                let _ = fs::remove_dir_all(&staging_dir);
                return Err("Dependencia requerida sin project_id ni version_id válidos".to_string());
            };

            let is_this_pinned = dep.version_id.is_some();
            if let Some((selected_vid, is_pinned)) = visited_projects.get(&dep_ver.project_id).cloned() {
                if selected_vid != dep_ver.id {
                    if !is_pinned && is_this_pinned {
                        files_to_download.retain(|(p, _, _)| p != &dep_ver.project_id);
                        installed_records.retain(|(p, _, _)| p != &dep_ver.project_id);
                    } else {
                        let _ = fs::remove_dir_all(&staging_dir);
                        return Err(format!(
                            "Conflicto de versiones: el proyecto {} requiere la versión {}, pero ya se seleccionó la versión {}",
                            dep_ver.project_id, dep_ver.id, selected_vid
                        ));
                    }
                } else {
                    continue;
                }
            }
            visited_projects.insert(dep_ver.project_id.clone(), (dep_ver.id.clone(), is_this_pinned));

            let primary = dep_ver
                .files
                .iter()
                .find(|f| f.primary)
                .cloned()
                .or_else(|| dep_ver.files.first().cloned())
                .ok_or_else(|| {
                    let _ = fs::remove_dir_all(&staging_dir);
                    format!("Dependencia {} no contiene ningún archivo descargable", dep_ver.id)
                })?;

            let dep_file_rel = Path::new(&primary.filename);
            if !is_safe_rel_path(dep_file_rel) {
                let _ = fs::remove_dir_all(&staging_dir);
                return Err(format!(
                    "Dependencia {} contiene un nombre de archivo no seguro: {}",
                    dep_ver.id, primary.filename
                ));
            }

            // Detección de dependencia ya satisfecha (por manifiesto o por archivo ya instalado en mods/)
            let mut dependency_already_satisfied = false;

            if let Some(installed_entry) = manifest_mods.get(&dep_ver.project_id) {
                let inst_path = mods_dir.join(&installed_entry.filename);
                if inst_path.is_file() && !installed_entry.filename.ends_with(".disabled") {
                    let mut hash_valid = false;
                    if let Some(sha512) = primary.hashes.get("sha512") {
                        if let Some(actual) = compute_file_sha512(&inst_path) {
                            if actual.eq_ignore_ascii_case(sha512) {
                                hash_valid = true;
                            }
                        }
                    } else if let Some(sha1) = primary.hashes.get("sha1") {
                        if let Some(actual) = compute_file_sha1(&inst_path) {
                            if actual.eq_ignore_ascii_case(sha1) {
                                hash_valid = true;
                            }
                        }
                    }
                    if hash_valid {
                        dependency_already_satisfied = true;
                    }
                }
            }

            // Si el archivo exacto ya existe en mods/ o si es Fabric API y ya hay un jar de Fabric API instalado
            if !dependency_already_satisfied {
                let direct_file = mods_dir.join(&primary.filename);
                if direct_file.is_file() {
                    dependency_already_satisfied = true;
                } else if primary.filename.starts_with("fabric-api") || dep_ver.project_id == "P7dR8mSH" {
                    if let Ok(entries) = fs::read_dir(&mods_dir) {
                        for e in entries.flatten() {
                            let n = e.file_name().to_string_lossy().to_string();
                            if n.starts_with("fabric-api") && (n.ends_with(".jar") || n.ends_with(".jar.disabled")) {
                                dependency_already_satisfied = true;
                                break;
                            }
                        }
                    }
                }
            }

            if dependency_already_satisfied {
                for sub_dep in &dep_ver.dependencies {
                    if sub_dep.dependency_type == "required" {
                        queue.push_back(sub_dep.clone());
                    }
                }
                continue;
            }

            if let Ok(entries) = fs::read_dir(&mods_dir) {
                for entry in entries.flatten() {
                    let name = entry.file_name().to_string_lossy().to_string();
                    if name.eq_ignore_ascii_case(&primary.filename) && name != primary.filename {
                        let is_own_old_file = manifest_mods
                            .get(&dep_ver.project_id)
                            .map(|e| e.filename == name)
                            .unwrap_or(false);
                        if !is_own_old_file {
                            let _ = fs::remove_dir_all(&staging_dir);
                            return Err(format!(
                                "Colisión de nombres de archivo case-insensitive: '{}' colisiona con '{}' existente en mods",
                                primary.filename, name
                            ));
                        }
                    }
                }
            }

            let existing_in_mods = mods_dir.join(&primary.filename);
            let mut matches_existing = false;
            if existing_in_mods.exists() {
                if let Some(sha512) = primary.hashes.get("sha512") {
                    if let Some(actual) = compute_file_sha512(&existing_in_mods) {
                        if actual.eq_ignore_ascii_case(sha512) {
                            matches_existing = true;
                        }
                    }
                } else if let Some(sha1) = primary.hashes.get("sha1") {
                    if let Some(actual) = compute_file_sha1(&existing_in_mods) {
                        if actual.eq_ignore_ascii_case(sha1) {
                            matches_existing = true;
                        }
                    }
                }
            }

            if !matches_existing {
                if existing_in_mods.exists() {
                    let existing_owners: Vec<&String> = manifest_mods
                        .iter()
                        .filter(|(_, entry)| entry.filename.eq_ignore_ascii_case(&primary.filename))
                        .map(|(pid, _)| pid)
                        .collect();

                    if !existing_owners.is_empty() {
                        if existing_owners.len() > 1 || existing_owners[0] != &dep_ver.project_id {
                            let _ = fs::remove_dir_all(&staging_dir);
                            return Err(format!(
                                "Colisión de nombres de archivo: '{}' ya pertenece a otro mod instalado ({:?})",
                                primary.filename, existing_owners
                            ));
                        }
                    } else {
                        let _ = fs::remove_dir_all(&staging_dir);
                        return Err(format!(
                            "Colisión de nombres de archivo: '{}' ya existe en mods y no coincide con la dependencia {}",
                            primary.filename, dep_ver.project_id
                        ));
                    }
                }

                if staged_filenames.contains(&primary.filename.to_lowercase()) {
                    let _ = fs::remove_dir_all(&staging_dir);
                    return Err(format!(
                        "Colisión de nombres de archivo entre dependencias requeridas: {}",
                        primary.filename
                    ));
                }
                staged_filenames.insert(primary.filename.to_lowercase());
                files_to_download.push((dep_ver.project_id.clone(), dep_ver.id.clone(), primary.clone()));
            } else {
                if let Some((owner_pid, _)) = manifest_mods.iter().find(|(pid, e)| {
                    e.filename.eq_ignore_ascii_case(&primary.filename) && *pid != &dep_ver.project_id
                }) {
                    let _ = fs::remove_dir_all(&staging_dir);
                    return Err(format!(
                        "Colisión de propiedad: '{}' ya pertenece a otro proyecto mod instalado ('{}')",
                        primary.filename, owner_pid
                    ));
                }

                if staged_filenames.contains(&primary.filename.to_lowercase()) {
                    let _ = fs::remove_dir_all(&staging_dir);
                    return Err(format!(
                        "Colisión de nombres de archivo entre dependencias: {}",
                        primary.filename
                    ));
                }
                staged_filenames.insert(primary.filename.to_lowercase());
                installed_records.push((
                    dep_ver.project_id.clone(),
                    primary.filename.clone(),
                    Some(dep_ver.id.clone()),
                ));
            }

            for sub_dep in dep_ver.dependencies {
                if sub_dep.dependency_type == "required" {
                    queue.push_back(sub_dep);
                }
            }
        }

        let staging_root_path = staging_dir.join(clean_filename);
        let root_res = Self::download_file_to(
            &client,
            download_url,
            &staging_root_path,
            root_size,
            &root_hashes,
        )
        .await;

        if let Err(e) = root_res {
            let _ = fs::remove_dir_all(&staging_dir);
            return Err(format!("Error descargando archivo principal {}: {}", clean_filename, e));
        }

        for (pid, vid, dep_file) in files_to_download {
            let staging_dep_path = staging_dir.join(&dep_file.filename);
            let dep_res = Self::download_file_to(
                &client,
                &dep_file.url,
                &staging_dep_path,
                dep_file.size,
                &dep_file.hashes,
            )
            .await;

            if let Err(e) = dep_res {
                let _ = fs::remove_dir_all(&staging_dir);
                return Err(format!("Error descargando dependencia {}: {}", dep_file.filename, e));
            }

            installed_records.push((pid, dep_file.filename, Some(vid)));
        }

        let mut staged_mod_ids: HashMap<String, String> = HashMap::new();
        let mut redundant_staging_files: HashSet<String> = HashSet::new();
        let staging_entries_check = fs::read_dir(&staging_dir).map_err(|e| e.to_string())?;

        for entry in staging_entries_check.flatten() {
            let path = entry.path();
            if path.is_file() && path.extension().map(|e| e == "jar").unwrap_or(false) {
                let staged_fname = entry.file_name().to_string_lossy().to_string();
                let staged_mids = extract_mod_ids_from_jar(&path);

                for mid in staged_mids {
                    if let Some(other_staged) = staged_mod_ids.get(&mid) {
                        if other_staged != &staged_fname {
                            let _ = fs::remove_dir_all(&staging_dir);
                            return Err(format!(
                                "Colisión de mod ID '{}': declarado tanto en '{}' como en '{}'",
                                mid, other_staged, staged_fname
                            ));
                        }
                    }

                    if let Some(existing_file) = installed_mod_map.get(&mid) {
                        let is_replacing_same_project = installed_records.iter().any(|(pid, new_fname, _)| {
                            new_fname == &staged_fname && (
                                existing_file == &staged_fname ||
                                manifest_mods.get(pid).map(|e| &e.filename) == Some(existing_file)
                            )
                        });

                        if !is_replacing_same_project {
                            if staged_fname != clean_filename {
                                // Es una dependencia secundaria que ya está cubierta por un mod instalado en mods/
                                redundant_staging_files.insert(staged_fname.clone());
                                break;
                            } else {
                                // Es el mod principal que actualiza o sustituye un archivo previo del mismo mod ID
                                installed_records.push((
                                    format!("legacy_{}", mid),
                                    staged_fname.clone(),
                                    resolved_vid.clone(),
                                ));
                            }
                        }
                    }

                    staged_mod_ids.insert(mid.clone(), staged_fname.clone());
                }
            }
        }

        // Eliminar dependencias redundantes descargadas que ya estaban presentes en mods/
        for redundant in redundant_staging_files {
            let _ = fs::remove_file(staging_dir.join(&redundant));
            installed_records.retain(|(_, fname, _)| fname != &redundant);
        }

        let backup_dir = staging_dir.join(".backup");
        fs::create_dir_all(&backup_dir).map_err(|e| e.to_string())?;

        let mut backed_up: Vec<(PathBuf, PathBuf)> = Vec::new();
        let mut moved_to_mods: Vec<PathBuf> = Vec::new();
        let mut final_size = 0u64;

        let commit_res = (|| -> Result<(), String> {
            for (pid, new_fname, _) in &installed_records {
                if let Some(old_entry) = manifest_mods.get(pid) {
                    if old_entry.filename != *new_fname {
                        let old_path = mods_dir.join(&old_entry.filename);
                        if old_path.exists() {
                            let b_dest = backup_dir.join(&old_entry.filename);
                            fs::rename(&old_path, &b_dest).map_err(|e| {
                                format!(
                                    "Fallo creando backup de versión previa {}: {}",
                                    old_entry.filename, e
                                )
                            })?;
                            backed_up.push((b_dest, old_path));
                        }
                    }
                }
            }

            let staging_entries = fs::read_dir(&staging_dir).map_err(|e| e.to_string())?;
            for entry in staging_entries.flatten() {
                let path = entry.path();
                if path.is_file() {
                    let fname = entry.file_name();
                    let dest = mods_dir.join(&fname);
                    if fname.to_string_lossy() == clean_filename {
                        final_size = fs::metadata(&path).map(|m| m.len()).unwrap_or(0);
                    }
                    if dest.exists() {
                        let b_dest = backup_dir.join(&fname);
                        fs::rename(&dest, &b_dest).map_err(|e| {
                            format!("Fallo creando backup de {}: {}", fname.to_string_lossy(), e)
                        })?;
                        backed_up.push((b_dest, dest.clone()));
                    }
                    fs::rename(&path, &dest).map_err(|e| {
                        format!("Error instalando archivo {}: {}", fname.to_string_lossy(), e)
                    })?;
                    moved_to_mods.push(dest);
                }
            }

            let manifest_path = mods_dir.join(".ghostty-mods.json");
            let (mut manifest, _) = load_and_prune_manifest(&mods_dir);

            for (pid, fname, vid) in &installed_records {
                let prev_pinned = manifest.mods.get(pid).map(|e| e.pinned).unwrap_or(false);
                manifest.mods.retain(|k, v| k == pid || &v.filename != fname);
                manifest.mods.insert(
                    pid.clone(),
                    InstalledModEntry {
                        filename: fname.clone(),
                        version_id: vid.clone(),
                        pinned: prev_pinned,
                    },
                );
            }

            let manifest_json = serde_json::to_string_pretty(&manifest)
                .map_err(|e| format!("Fallo serializando manifiesto: {}", e))?;
            let temp_manifest = manifest_path.with_extension(format!("tmp.{}", Uuid::new_v4()));

            fs::write(&temp_manifest, manifest_json).map_err(|e| {
                let _ = fs::remove_file(&temp_manifest);
                format!("Error escribiendo manifiesto temporal: {}", e)
            })?;

            safe_replace_file(&temp_manifest, &manifest_path).map_err(|e| {
                let _ = fs::remove_file(&temp_manifest);
                format!("Error renombrando manifiesto final: {}", e)
            })?;

            Ok(())
        })();

        if let Err(e) = commit_res {
            let mut failed_cleanups = Vec::new();
            for moved in &moved_to_mods {
                if moved.exists() {
                    if let Err(err) = fs::remove_file(moved) {
                        failed_cleanups.push(format!("Fallo eliminando {}: {}", moved.display(), err));
                    }
                }
            }
            for (b_src, orig_dest) in &backed_up {
                if let Err(err) = safe_replace_file(b_src, orig_dest) {
                    failed_cleanups.push(format!("Fallo restaurando backup {}: {}", orig_dest.display(), err));
                }
            }
            if !failed_cleanups.is_empty() {
                return Err(format!(
                    "Fallo durante instalación de mods: {}. ALERTA: No se pudieron limpiar/restaurar algunos archivos; el directorio de staging y los backups se han conservado intactos en '{}'. Errores: {}",
                    e,
                    backup_dir.display(),
                    failed_cleanups.join("; ")
                ));
            }
            let _ = fs::remove_dir_all(&staging_dir);
            return Err(e);
        }

        let _ = fs::remove_dir_all(&staging_dir);

        Ok(ModFileInfo {
            icon: None,
            filename: clean_filename.to_string(),
            enabled: clean_filename.ends_with(".jar"),
            size: final_size,
        })
    }

    pub async fn check_content_updates(
        instance_id: &str,
        kind: &str,
    ) -> Result<ContentUpdateCheckResult, String> {
        let valid_kind = validate_content_kind(kind)?;
        let instance = LauncherManager::load_instances()?
            .into_iter()
            .find(|i| i.id == instance_id)
            .ok_or_else(|| format!("Instancia '{}' no encontrada", instance_id))?;

        let content_dir = InstanceManager::content_dir(instance_id, valid_kind)?;
        let pinned_keys = load_pinned_keys(&content_dir);
        let content_dir_clone = content_dir.clone();
        let hashed_files = tokio::task::spawn_blocking(move || scan_and_hash_content(&content_dir_clone))
            .await
            .map_err(|e| format!("Error escaneando contenido: {}", e))?;

        let total_files = hashed_files.len();
        if total_files == 0 {
            return Ok(ContentUpdateCheckResult {
                updates: Vec::new(),
                unverified_files: Vec::new(),
                checked_count: 0,
                total_files: 0,
            });
        }

        let mut hash_to_filenames: HashMap<String, Vec<String>> = HashMap::new();
        let mut unverified_files: Vec<String> = Vec::new();
        let mut all_hashes: Vec<String> = Vec::new();

        for (filename, maybe_sha1) in hashed_files {
            if let Some(sha1) = maybe_sha1 {
                hash_to_filenames
                    .entry(sha1.clone())
                    .or_default()
                    .push(filename);
                if !all_hashes.contains(&sha1) {
                    all_hashes.push(sha1);
                }
            } else {
                unverified_files.push(filename);
            }
        }

        let client = Self::get_http_client()?;
        let current_by_hash = Self::lookup_versions_by_hashes(&client, &all_hashes).await?;

        let mut verified_hashes: Vec<String> = Vec::new();
        for (hash, filenames) in &hash_to_filenames {
            if current_by_hash.contains_key(hash) {
                verified_hashes.push(hash.clone());
            } else {
                unverified_files.extend(filenames.iter().cloned());
            }
        }
        unverified_files.sort_by(|a, b| a.to_lowercase().cmp(&b.to_lowercase()));

        let checked_count = hash_to_filenames
            .iter()
            .filter(|(h, _)| current_by_hash.contains_key(*h))
            .map(|(_, fns)| fns.len())
            .sum();

        if verified_hashes.is_empty() {
            return Ok(ContentUpdateCheckResult {
                updates: Vec::new(),
                unverified_files,
                checked_count: 0,
                total_files,
            });
        }

        let loaders = content_loaders_for_update(valid_kind, &instance.loader);
        let latest_by_hash = Self::lookup_latest_updates_by_hashes(
            &client,
            &verified_hashes,
            &loaders,
            &instance.mc_version,
        )
        .await?;

        let mut updates: Vec<ContentUpdateInfo> = Vec::new();
        for hash in &verified_hashes {
            let Some(current_ver) = current_by_hash.get(hash) else {
                continue;
            };
            let Some(latest_ver) = latest_by_hash.get(hash) else {
                continue;
            };
            if latest_ver.id == current_ver.id {
                continue;
            }
            let Some(target_file) = latest_ver
                .files
                .iter()
                .find(|f| f.primary)
                .or_else(|| latest_ver.files.first())
            else {
                continue;
            };
            if target_file
                .hashes
                .get("sha1")
                .is_some_and(|h| h.eq_ignore_ascii_case(hash))
            {
                continue;
            }

            if let Some(filenames) = hash_to_filenames.get(hash) {
                for filename in filenames {
                    let final_name =
                        apply_disabled_suffix(&target_file.filename, filename.ends_with(".disabled"));
                    let is_pinned = pinned_keys.contains(&normalize_pin_key(filename));
                    updates.push(ContentUpdateInfo {
                        filename: filename.clone(),
                        project_id: latest_ver.project_id.clone(),
                        current_version_id: Some(current_ver.id.clone()),
                        current_version_number: Some(current_ver.version_number.clone()),
                        latest_version_id: latest_ver.id.clone(),
                        latest_version_number: latest_ver.version_number.clone(),
                        latest_version_name: latest_ver.name.clone(),
                        new_filename: final_name,
                        date_published: latest_ver.date_published.clone(),
                        pinned: is_pinned,
                    });
                }
            }
        }

        updates.sort_by(|a, b| a.filename.to_lowercase().cmp(&b.filename.to_lowercase()));

        Ok(ContentUpdateCheckResult {
            updates,
            unverified_files,
            checked_count,
            total_files,
        })
    }

    pub async fn update_content_item(
        instance_id: &str,
        kind: &str,
        current_filename: &str,
        target_version_id: &str,
    ) -> Result<ContentUpdateApplyResult, String> {
        let valid_kind = validate_content_kind(kind)?;
        let instance = LauncherManager::load_instances()?
            .into_iter()
            .find(|i| i.id == instance_id)
            .ok_or_else(|| format!("Instancia '{}' no encontrada", instance_id))?;

        let content_dir = InstanceManager::content_dir(instance_id, valid_kind)?;
        let current_path = crate::instances::safe_content_path(&content_dir, current_filename)?;
        if !current_path.is_file() {
            return Err(format!("El archivo '{}' ya no existe en la estancia", current_filename));
        }

        let version = Self::get_version(target_version_id).await?;
        if !version.game_versions.is_empty()
            && !version.game_versions.iter().any(|v| v == &instance.mc_version)
        {
            return Err(format!(
                "La versión '{}' no es compatible con Minecraft {}",
                version.version_number, instance.mc_version
            ));
        }
        if valid_kind == "mods"
            && !instance.loader.eq_ignore_ascii_case("vanilla")
            && !version.loaders.is_empty()
            && !version
                .loaders
                .iter()
                .any(|l| l.eq_ignore_ascii_case(&instance.loader))
        {
            return Err(format!(
                "La versión '{}' no es compatible con el loader {}",
                version.version_number, instance.loader
            ));
        }

        let target_file = version
            .files
            .iter()
            .find(|f| f.primary)
            .or_else(|| version.files.first())
            .ok_or_else(|| "La versión de Modrinth no contiene archivos descargables".to_string())?;

        if target_file.filename.trim().is_empty() {
            return Err("Nombre de archivo remoto inválido".to_string());
        }
        let _ = crate::instances::safe_content_path(&content_dir, &target_file.filename)?;
        validate_modrinth_url(&target_file.url)?;
        if target_file.size > MAX_MOD_FILE_SIZE {
            return Err(format!(
                "El archivo excede el tamaño máximo permitido ({} MB)",
                MAX_MOD_FILE_SIZE / (1024 * 1024)
            ));
        }

        let was_disabled = current_filename.ends_with(".disabled");
        let final_filename = apply_disabled_suffix(&target_file.filename, was_disabled);
        let final_path = crate::instances::safe_content_path(&content_dir, &final_filename)?;

        let inst_dir = InstanceManager::get_instance_dir(instance_id)?;
        let staging_root = inst_dir
            .join(".ghostty-staging")
            .join(Uuid::new_v4().to_string());
        fs::create_dir_all(&staging_root).map_err(|e| e.to_string())?;

        let staged_path = staging_root.join("candidate.bin");
        let client = Self::get_http_client()?;
        let final_size = match Self::download_file_to(
            &client,
            &target_file.url,
            &staged_path,
            target_file.size,
            &target_file.hashes,
        )
        .await
        {
            Ok(sz) => sz,
            Err(e) => {
                let _ = fs::remove_dir_all(&staging_root);
                return Err(e);
            }
        };

        let missing_dependencies = if valid_kind == "mods" {
            Self::find_missing_required_dependencies(&content_dir, &version).await
        } else {
            Vec::new()
        };

        let backup_dir = staging_root.join("backup");
        fs::create_dir_all(&backup_dir).map_err(|e| {
            let _ = fs::remove_dir_all(&staging_root);
            e.to_string()
        })?;

        let instance_lock = get_instance_lock(instance_id);
        let _guard = instance_lock.lock().await;

        if !current_path.is_file() {
            let _ = fs::remove_dir_all(&staging_root);
            return Err(format!(
                "El archivo '{}' fue movido o eliminado durante la descarga",
                current_filename
            ));
        }

        if let Err(e) = swap_staged_content(&current_path, &staged_path, &final_path, &backup_dir) {
            let _ = fs::remove_dir_all(&staging_root);
            return Err(e);
        }

        if valid_kind == "mods" {
            if let Err(e) = record_manifest_update(
                &content_dir,
                current_filename,
                &version.project_id,
                &final_filename,
                &version.id,
            ) {
                eprintln!("[modrinth] advertencia actualizando manifiesto de mods: {}", e);
            }
        }
        rename_pin_key_if_present(&content_dir, current_filename, &final_filename);

        let _ = fs::remove_dir_all(&staging_root);

        Ok(ContentUpdateApplyResult {
            updated_file: ModFileInfo {
                icon: None,
                filename: final_filename.clone(),
                enabled: !final_filename.ends_with(".disabled"),
                size: final_size,
            },
            previous_filename: current_filename.to_string(),
            project_id: version.project_id,
            version_id: version.id,
            version_number: version.version_number,
            missing_dependencies,
        })
    }

    async fn lookup_versions_by_hashes(
        client: &reqwest::Client,
        hashes: &[String],
    ) -> Result<HashMap<String, ModrinthVersion>, String> {
        let mut out = HashMap::new();
        for chunk in hashes.chunks(100) {
            let payload = serde_json::json!({
                "hashes": chunk,
                "algorithm": "sha1"
            });
            let partial = Self::post_modrinth_hash_map(
                client,
                "https://api.modrinth.com/v2/version_files",
                &payload,
            )
            .await?;
            out.extend(partial);
        }
        Ok(out)
    }

    async fn lookup_latest_updates_by_hashes(
        client: &reqwest::Client,
        hashes: &[String],
        loaders: &[String],
        mc_version: &str,
    ) -> Result<HashMap<String, ModrinthVersion>, String> {
        let mut out = HashMap::new();
        for chunk in hashes.chunks(100) {
            let payload = serde_json::json!({
                "hashes": chunk,
                "algorithm": "sha1",
                "loaders": loaders,
                "game_versions": [mc_version]
            });
            let partial = Self::post_modrinth_hash_map(
                client,
                "https://api.modrinth.com/v2/version_files/update",
                &payload,
            )
            .await?;
            out.extend(partial);
        }
        Ok(out)
    }

    async fn post_modrinth_hash_map(
        client: &reqwest::Client,
        url: &str,
        payload: &Value,
    ) -> Result<HashMap<String, ModrinthVersion>, String> {
        let mut attempts = 0u8;
        loop {
            attempts += 1;
            let resp = client
                .post(url)
                .json(payload)
                .send()
                .await
                .map_err(|e| format!("Error conectando con Modrinth: {}", e))?;

            if resp.status().as_u16() == 429 && attempts <= 2 {
                let wait_secs = resp
                    .headers()
                    .get("retry-after")
                    .and_then(|v| v.to_str().ok())
                    .and_then(|s| s.parse::<u64>().ok())
                    .unwrap_or(2)
                    .min(5);
                tokio::time::sleep(std::time::Duration::from_secs(wait_secs)).await;
                continue;
            }

            if !resp.status().is_success() {
                return Err(format!("Error HTTP de Modrinth: {}", resp.status()));
            }

            return resp
                .json::<HashMap<String, ModrinthVersion>>()
                .await
                .map_err(|e| format!("Error parseando respuesta de Modrinth: {}", e));
        }
    }

    async fn find_missing_required_dependencies(
        mods_dir: &Path,
        version: &ModrinthVersion,
    ) -> Vec<String> {
        let (installed_project_ids, _, _) = collect_installed_identifiers(mods_dir);
        let mut missing = Vec::new();
        for dep in &version.dependencies {
            if dep.dependency_type.eq_ignore_ascii_case("required") {
                if let Some(pid) = &dep.project_id {
                    if !installed_project_ids.contains(pid) {
                        let label = match Self::get_project(pid).await {
                            Ok(proj) => proj.title,
                            Err(_) => pid.clone(),
                        };
                        if !missing.contains(&label) {
                            missing.push(label);
                        }
                    }
                }
            }
        }
        missing
    }

    pub fn get_pinned_content(instance_id: &str, kind: &str) -> Result<Vec<String>, String> {
        let valid_kind = validate_content_kind(kind)?;
        let content_dir = InstanceManager::content_dir(instance_id, valid_kind)?;
        let mut list: Vec<String> = load_pinned_keys(&content_dir).into_iter().collect();
        list.sort();
        Ok(list)
    }

    pub fn toggle_content_pin(
        instance_id: &str,
        kind: &str,
        filename: &str,
    ) -> Result<Vec<String>, String> {
        let valid_kind = validate_content_kind(kind)?;
        let content_dir = InstanceManager::content_dir(instance_id, valid_kind)?;
        let _ = crate::instances::safe_content_path(&content_dir, filename)?;
        let key = normalize_pin_key(filename);
        let mut pins = load_pinned_keys(&content_dir);
        let now_pinned = if pins.contains(&key) {
            pins.remove(&key);
            false
        } else {
            pins.insert(key.clone());
            true
        };
        save_pinned_keys(&content_dir, &pins)?;

        if valid_kind == "mods" {
            let manifest_path = content_dir.join(".ghostty-mods.json");
            let (mut manifest, _) = load_and_prune_manifest(&content_dir);
            let mut changed = false;
            for entry in manifest.mods.values_mut() {
                if normalize_pin_key(&entry.filename) == key {
                    entry.pinned = now_pinned;
                    changed = true;
                }
            }
            if changed {
                let _ = crate::security::atomic_write_json(&manifest_path, &manifest, None);
            }
        }

        let mut list: Vec<String> = pins.into_iter().collect();
        list.sort();
        Ok(list)
    }

    /// Resuelve un mod ID / slug de dependencia faltante (ej. `fabric-api`, `cloth-config`)
    /// en Modrinth y lo instala en la instancia usando `install_mod_file`.
    pub async fn resolve_and_install_dependency(
        instance_id: &str,
        dep_mod_id: &str,
    ) -> Result<ModFileInfo, String> {
        let clean_dep = dep_mod_id.trim();
        if clean_dep.is_empty() {
            return Err("Identificador de dependencia vacío".to_string());
        }

        let instances = LauncherManager::load_instances()?;
        let instance = instances
            .iter()
            .find(|i| i.id == instance_id)
            .ok_or_else(|| format!("Estancia con ID {} no encontrada", instance_id))?;

        let loader = instance.loader.to_lowercase();
        let mc_version = instance.mc_version.clone();
        let lower_dep = clean_dep.to_ascii_lowercase();

        // Mapeos conocidos entre modId interno y project ID/slug de Modrinth
        let direct_candidate = match lower_dep.as_str() {
            "fabric" | "fabric-api" | "fabric_api" => Some("P7dR8mSH".to_string()),
            "quilted_fabric_api" | "qsl" => Some("qvIfYCYJ".to_string()),
            "forge" | "neoforge" | "minecraft" | "java" | "fabricloader" => {
                return Err(format!(
                    "'{}' es un componente base del cargador/juego, no una dependencia descargable.",
                    clean_dep
                ));
            }
            _ => None,
        };

        let mut candidate_project_ids: Vec<String> = Vec::new();
        if let Some(known_id) = direct_candidate {
            candidate_project_ids.push(known_id);
        } else {
            // Intentar slug directo (normalizando underscores a guiones)
            if Self::get_project(clean_dep).await.is_ok() {
                candidate_project_ids.push(clean_dep.to_string());
            }
            let hyphenated = clean_dep.replace('_', "-");
            if hyphenated != clean_dep && Self::get_project(&hyphenated).await.is_ok() {
                candidate_project_ids.push(hyphenated);
            }

            if candidate_project_ids.is_empty() {
                let search_res = Self::search_mods(
                    &clean_dep.replace(['_', '-'], " "),
                    Some(&loader),
                    Some(&mc_version),
                    Some("mod"),
                    8,
                    0,
                    Some("relevance"),
                )
                .await?;
                let norm_target = lower_dep.replace(['-', '_'], "");
                let mut sorted_hits = search_res.hits;
                sorted_hits.sort_by_key(|h| {
                    let norm_slug = h.slug.to_ascii_lowercase().replace(['-', '_'], "");
                    if norm_slug == norm_target {
                        0
                    } else if norm_slug.contains(&norm_target) {
                        1
                    } else {
                        2
                    }
                });
                for hit in sorted_hits.into_iter().take(3) {
                    if !candidate_project_ids.contains(&hit.project_id) {
                        candidate_project_ids.push(hit.project_id);
                    }
                }
            }
        }

        if candidate_project_ids.is_empty() {
            return Err(format!(
                "No se encontró '{}' en Modrinth para {} {}",
                clean_dep, loader, mc_version
            ));
        }

        let parts: Vec<&str> = mc_version.split('.').collect();
        let series_prefix = if parts.len() >= 2 {
            format!("{}.{}", parts[0], parts[1])
        } else {
            mc_version.clone()
        };

        for pid in &candidate_project_ids {
            let mut vers = Self::get_project_versions(pid, Some(&loader), Some(&mc_version))
                .await
                .unwrap_or_default();
            sort_versions_by_stability_and_date(&mut vers);

            if vers.is_empty() {
                let all_vers = Self::get_project_versions(pid, Some(&loader), None)
                    .await
                    .unwrap_or_default();
                let series_dot = format!("{series_prefix}.");
                vers = all_vers
                    .into_iter()
                    .filter(|v| {
                        v.game_versions
                            .iter()
                            .any(|gv| gv == &mc_version || gv == &series_prefix || gv.starts_with(&series_dot))
                    })
                    .collect();
                sort_versions_by_stability_and_date(&mut vers);
            }

            if let Some(ver) = vers.into_iter().next() {
                if let Some(primary) = ver
                    .files
                    .iter()
                    .find(|f| f.primary)
                    .or_else(|| ver.files.first())
                {
                    return Self::install_mod_file(
                        instance_id,
                        &primary.url,
                        &primary.filename,
                        Some(&ver.id),
                    )
                    .await;
                }
            }
        }

        Err(format!(
            "No hay versión compatible de '{}' para {} en Minecraft {}",
            clean_dep, loader, mc_version
        ))
    }
}

pub(crate) fn normalize_pin_key(filename: &str) -> String {
    filename
        .trim()
        .strip_suffix(".disabled")
        .unwrap_or(filename.trim())
        .to_string()
}

pub(crate) fn load_pinned_keys(content_dir: &Path) -> HashSet<String> {
    let path = content_dir.join(".ghostty-pins.json");
    let raw: Vec<String> = fs::read_to_string(&path)
        .ok()
        .and_then(|c| serde_json::from_str(&c).ok())
        .unwrap_or_default();
    raw.into_iter().map(|s| normalize_pin_key(&s)).collect()
}

fn save_pinned_keys(content_dir: &Path, pins: &HashSet<String>) -> Result<(), String> {
    let path = content_dir.join(".ghostty-pins.json");
    let mut sorted: Vec<String> = pins.iter().cloned().collect();
    sorted.sort();
    let json = serde_json::to_string_pretty(&sorted).map_err(|e| e.to_string())?;
    let tmp = path.with_extension(format!("tmp.{}", Uuid::new_v4()));
    fs::write(&tmp, json).map_err(|e| {
        let _ = fs::remove_file(&tmp);
        e.to_string()
    })?;
    safe_replace_file(&tmp, &path).map_err(|e| {
        let _ = fs::remove_file(&tmp);
        e.to_string()
    })
}

fn rename_pin_key_if_present(content_dir: &Path, old_filename: &str, new_filename: &str) {
    let old_key = normalize_pin_key(old_filename);
    let new_key = normalize_pin_key(new_filename);
    if old_key == new_key {
        return;
    }
    let mut pins = load_pinned_keys(content_dir);
    if pins.remove(&old_key) {
        pins.insert(new_key);
        let _ = save_pinned_keys(content_dir, &pins);
    }
}

fn validate_content_kind(kind: &str) -> Result<&'static str, String> {
    match kind {
        "mods" => Ok("mods"),
        "resourcepacks" => Ok("resourcepacks"),
        "shaderpacks" => Ok("shaderpacks"),
        _ => Err(format!("Categoría de contenido no soportada: '{}'", kind)),
    }
}

fn content_loaders_for_update(kind: &str, instance_loader: &str) -> Vec<String> {
    match kind {
        "resourcepacks" => vec!["minecraft".to_string()],
        "shaderpacks" => vec![
            "iris".to_string(),
            "optifine".to_string(),
            "canvas".to_string(),
            "minecraft".to_string(),
        ],
        _ => {
            let lower = instance_loader.trim().to_lowercase();
            if lower.is_empty() || lower == "vanilla" {
                vec!["minecraft".to_string()]
            } else {
                vec![lower]
            }
        }
    }
}

fn apply_disabled_suffix(filename: &str, disabled: bool) -> String {
    let base = filename.strip_suffix(".disabled").unwrap_or(filename);
    if disabled {
        format!("{}.disabled", base)
    } else {
        base.to_string()
    }
}

fn scan_and_hash_content(dir: &Path) -> Vec<(String, Option<String>)> {
    let mut results = Vec::new();
    let Ok(entries) = fs::read_dir(dir) else {
        return results;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if !path.is_file() {
            continue;
        }
        let fname = entry.file_name().to_string_lossy().to_string();
        let is_content = fname.ends_with(".jar")
            || fname.ends_with(".jar.disabled")
            || fname.ends_with(".zip")
            || fname.ends_with(".zip.disabled");
        if is_content {
            let sha1 = compute_file_sha1(&path);
            results.push((fname, sha1));
        }
    }
    results
}

fn swap_staged_content(
    current_path: &Path,
    staged_path: &Path,
    final_path: &Path,
    backup_dir: &Path,
) -> Result<(), String> {
    let current_backup = backup_dir.join("previous.bin");
    fs::rename(current_path, &current_backup).map_err(|e| {
        format!(
            "No se pudo respaldar '{}': {}",
            current_path.display(),
            e
        )
    })?;

    let mut collision_backup: Option<PathBuf> = None;
    if final_path != current_path && final_path.exists() {
        let cb = backup_dir.join("collision.bin");
        if let Err(e) = fs::rename(final_path, &cb) {
            let _ = fs::rename(&current_backup, current_path);
            return Err(format!(
                "No se pudo respaldar colisión '{}': {}",
                final_path.display(),
                e
            ));
        }
        collision_backup = Some(cb);
    }

    if let Err(e) = fs::rename(staged_path, final_path) {
        let _ = fs::rename(&current_backup, current_path);
        if let Some(cb) = collision_backup {
            let _ = fs::rename(cb, final_path);
        }
        return Err(format!("Error aplicando actualización: {}", e));
    }

    Ok(())
}

fn record_manifest_update(
    mods_dir: &Path,
    old_filename: &str,
    project_id: &str,
    new_filename: &str,
    version_id: &str,
) -> Result<(), String> {
    let manifest_path = mods_dir.join(".ghostty-mods.json");
    let (mut manifest, _) = load_and_prune_manifest(mods_dir);
    let pins = load_pinned_keys(mods_dir);
    let is_pinned = pins.contains(&normalize_pin_key(old_filename))
        || pins.contains(&normalize_pin_key(new_filename));
    manifest.mods.retain(|pid, entry| {
        pid != project_id && entry.filename != old_filename && entry.filename != new_filename
    });
    manifest.mods.insert(
        project_id.to_string(),
        InstalledModEntry {
            filename: new_filename.to_string(),
            version_id: Some(version_id.to_string()),
            pinned: is_pinned,
        },
    );
    let manifest_json = serde_json::to_string_pretty(&manifest)
        .map_err(|e| format!("Fallo serializando manifiesto: {}", e))?;
    let temp_manifest = manifest_path.with_extension(format!("tmp.{}", Uuid::new_v4()));
    fs::write(&temp_manifest, manifest_json).map_err(|e| {
        let _ = fs::remove_file(&temp_manifest);
        e.to_string()
    })?;
    safe_replace_file(&temp_manifest, &manifest_path).map_err(|e| {
        let _ = fs::remove_file(&temp_manifest);
        e.to_string()
    })?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_extract_mod_ids_from_dummy() {
        let temp_dir = std::env::temp_dir();
        let dummy_path = temp_dir.join(format!("dummy_{}.jar", Uuid::new_v4()));
        {
            let file = File::create(&dummy_path).unwrap();
            let mut zip = zip::ZipWriter::new(file);
            zip.start_file("fabric.mod.json", zip::write::SimpleFileOptions::default()).unwrap();
            zip.write_all(br#"{"id": "test-mod", "version": "1.0.0"}"#).unwrap();
            zip.finish().unwrap();
        }

        let ids = extract_mod_ids_from_jar(&dummy_path);
        assert_eq!(ids, vec!["test-mod"]);
        let _ = fs::remove_file(dummy_path);
    }

    #[test]
    fn test_validate_modrinth_url() {
        assert!(validate_modrinth_url("https://cdn.modrinth.com/data/ABC/file.jar").is_ok());
        assert!(validate_modrinth_url("https://edge.modrinth.com/data/ABC/file.jar").is_ok());
        assert!(validate_modrinth_url("http://cdn.modrinth.com/insecure.jar").is_err());
        assert!(validate_modrinth_url("https://evil.com/malicious.jar").is_err());
    }

    #[test]
    fn test_sort_versions_by_stability_and_date() {
        let mut vers = vec![
            ModrinthVersion {
                id: "v_beta_new".into(),
                project_id: "p1".into(),
                name: "Beta New".into(),
                version_number: "2.0-beta".into(),
                game_versions: vec!["1.21.11".into()],
                loaders: vec!["fabric".into()],
                files: vec![],
                dependencies: vec![],
                version_type: "beta".into(),
                date_published: "2026-11-02T10:00:00Z".into(),
            },
            ModrinthVersion {
                id: "v_release_stable".into(),
                project_id: "p1".into(),
                name: "Stable Release".into(),
                version_number: "1.9.0".into(),
                game_versions: vec!["1.21.11".into()],
                loaders: vec!["fabric".into()],
                files: vec![],
                dependencies: vec![],
                version_type: "release".into(),
                date_published: "2026-11-01T10:00:00Z".into(),
            },
            ModrinthVersion {
                id: "v_alpha".into(),
                project_id: "p1".into(),
                name: "Alpha".into(),
                version_number: "2.1-alpha".into(),
                game_versions: vec!["1.21.11".into()],
                loaders: vec!["fabric".into()],
                files: vec![],
                dependencies: vec![],
                version_type: "alpha".into(),
                date_published: "2026-11-02T12:00:00Z".into(),
            },
        ];

        sort_versions_by_stability_and_date(&mut vers);
        assert_eq!(vers[0].id, "v_release_stable", "Release must come before beta and alpha");
        assert_eq!(vers[1].id, "v_beta_new", "Beta must come before alpha");
        assert_eq!(vers[2].id, "v_alpha");
    }

    #[test]
    fn test_apply_disabled_suffix_preserves_without_doubling() {
        assert_eq!(apply_disabled_suffix("sodium-0.6.0.jar", false), "sodium-0.6.0.jar");
        assert_eq!(apply_disabled_suffix("sodium-0.6.0.jar", true), "sodium-0.6.0.jar.disabled");
        assert_eq!(apply_disabled_suffix("sodium-0.6.0.jar.disabled", true), "sodium-0.6.0.jar.disabled");
        assert_eq!(apply_disabled_suffix("pack.zip.disabled", false), "pack.zip");
    }

    #[test]
    fn test_validate_content_kind_and_loaders() {
        assert_eq!(validate_content_kind("mods").unwrap(), "mods");
        assert_eq!(validate_content_kind("resourcepacks").unwrap(), "resourcepacks");
        assert_eq!(validate_content_kind("shaderpacks").unwrap(), "shaderpacks");
        assert!(validate_content_kind("../mods").is_err());

        assert_eq!(content_loaders_for_update("mods", "Fabric"), vec!["fabric"]);
        assert_eq!(content_loaders_for_update("resourcepacks", "fabric"), vec!["minecraft"]);
        assert!(content_loaders_for_update("shaderpacks", "fabric").contains(&"iris".to_string()));
    }

    #[test]
    fn test_swap_staged_content_and_rollback() {
        let base = std::env::temp_dir().join(format!("ghostty_swap_{}", Uuid::new_v4()));
        let mods_dir = base.join("mods");
        let backup_dir = base.join("backup");
        fs::create_dir_all(&mods_dir).unwrap();
        fs::create_dir_all(&backup_dir).unwrap();

        let old_file = mods_dir.join("mod-1.0.jar.disabled");
        let new_file = mods_dir.join("mod-2.0.jar.disabled");
        let staged = base.join("staged.bin");
        fs::write(&old_file, b"old-bytes").unwrap();
        fs::write(&staged, b"new-bytes").unwrap();

        swap_staged_content(&old_file, &staged, &new_file, &backup_dir).unwrap();
        assert!(!old_file.exists());
        assert_eq!(fs::read(&new_file).unwrap(), b"new-bytes");

        // Rollback check when staged source does not exist
        let missing_staged = base.join("missing.bin");
        let target_third = mods_dir.join("mod-3.0.jar.disabled");
        let err = swap_staged_content(&new_file, &missing_staged, &target_third, &backup_dir);
        assert!(err.is_err());
        assert_eq!(fs::read(&new_file).unwrap(), b"new-bytes");
        assert!(!target_third.exists());

        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn test_record_manifest_update_updates_entry() {
        let base = std::env::temp_dir().join(format!("ghostty_manifest_{}", Uuid::new_v4()));
        fs::create_dir_all(&base).unwrap();
        let jar_old = base.join("old.jar");
        let jar_new = base.join("new.jar");
        fs::write(&jar_new, b"new").unwrap();

        record_manifest_update(&base, "old.jar", "proj123", "new.jar", "ver999").unwrap();
        let (_, map) = load_and_prune_manifest(&base);
        let entry = map.get("proj123").unwrap();
        assert_eq!(entry.filename, "new.jar");
        assert_eq!(entry.version_id.as_deref(), Some("ver999"));
        assert!(!jar_old.exists());

        let _ = fs::remove_dir_all(&base);
    }
}
