use crate::instances::InstanceManager;
use crate::models::ModFileInfo;
use crate::modpack::ModpackFile;
use crate::modrinth::{ModrinthFile, ModrinthSearchHit, ModrinthSearchResponse, ModrinthVersion};
use crate::security::{
    download_verified_to_file, send_with_backoff, validate_download_url, validate_single_segment,
    DownloadPolicy, ExpectedHash,
};
use serde::Deserialize;
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::PathBuf;

const CURSEFORGE_API_BASE: &str = "https://api.curseforge.com/v1";
const DEFAULT_CURSEFORGE_PROXY_URL: &str = "https://cf-api.raiden-network.us.ci/v1";
const MINECRAFT_GAME_ID: u32 = 432;

#[derive(Debug, Deserialize)]
struct CfListResponse<T> {
    data: Vec<T>,
    #[serde(default)]
    pagination: Option<CfPagination>,
}

#[derive(Debug, Deserialize)]
struct CfSingleResponse<T> {
    data: T,
}

#[derive(Debug, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
struct CfPagination {
    #[serde(default)]
    index: u32,
    #[serde(default)]
    page_size: u32,
    #[serde(default)]
    total_count: u32,
}

#[derive(Debug, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
struct CfMod {
    id: u64,
    #[serde(default)]
    name: String,
    #[serde(default)]
    slug: String,
    #[serde(default)]
    summary: String,
    #[serde(default)]
    download_count: f64,
    #[serde(default)]
    thumbs_up_count: f64,
    #[serde(default)]
    authors: Vec<CfAuthor>,
    #[serde(default)]
    categories: Vec<CfCategory>,
    #[serde(default)]
    logo: Option<CfLogo>,
    #[serde(default)]
    main_file_id: Option<u64>,
    #[serde(default)]
    latest_files_indexes: Vec<CfFileIndex>,
    #[serde(default)]
    date_created: String,
    #[serde(default)]
    date_modified: String,
}

#[derive(Debug, Deserialize, Default)]
struct CfAuthor {
    #[serde(default)]
    name: String,
}

#[derive(Debug, Deserialize, Default)]
struct CfCategory {
    #[serde(default)]
    name: String,
}

#[derive(Debug, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
struct CfLogo {
    #[serde(default)]
    thumbnail_url: Option<String>,
    #[serde(default)]
    url: Option<String>,
}

#[derive(Debug, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
struct CfFileIndex {
    #[serde(default)]
    game_version: String,
    #[serde(default)]
    mod_loader: Option<u32>,
}

#[derive(Debug, Deserialize, Clone)]
#[serde(rename_all = "camelCase")]
pub struct CfFile {
    pub id: u64,
    #[serde(default)]
    pub mod_id: u64,
    #[serde(default)]
    pub display_name: String,
    #[serde(default)]
    pub file_name: String,
    #[serde(default)]
    pub release_type: u32,
    #[serde(default)]
    pub file_date: String,
    #[serde(default)]
    pub file_length: u64,
    #[serde(default)]
    pub download_url: Option<String>,
    #[serde(default)]
    pub game_versions: Vec<String>,
    #[serde(default)]
    pub hashes: Vec<CfHash>,
}

#[derive(Debug, Deserialize, Clone)]
pub struct CfHash {
    #[serde(default)]
    pub value: String,
    #[serde(default)]
    pub algo: u32,
}

pub struct CurseForgeClient;

fn url_encode(input: &str) -> String {
    let mut out = String::with_capacity(input.len() * 2);
    for b in input.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char);
            }
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

pub fn class_id_for_project_type(project_type: &str) -> u32 {
    match project_type.trim().to_ascii_lowercase().as_str() {
        "modpack" => 4471,
        "resourcepack" => 12,
        "shader" | "shaderpack" => 6552,
        _ => 6, // Minecraft Mods
    }
}

pub fn mod_loader_type_id(loader: &str) -> Option<u32> {
    match loader.trim().to_ascii_lowercase().as_str() {
        "forge" => Some(1),
        "fabric" => Some(4),
        "quilt" => Some(5),
        "neoforge" => Some(6),
        _ => None,
    }
}

fn loader_name_from_id(id: u32) -> Option<&'static str> {
    match id {
        1 => Some("forge"),
        4 => Some("fabric"),
        5 => Some("quilt"),
        6 => Some("neoforge"),
        _ => None,
    }
}

fn sort_field_for(sort_by: &str) -> u32 {
    match sort_by.trim().to_ascii_lowercase().as_str() {
        "downloads" => 6,
        "newest" | "updated" => 3,
        _ => 2, // Popularity
    }
}

pub fn strip_cf_prefix(id: &str) -> Result<u64, String> {
    let raw = id.trim();
    let numeric = raw.strip_prefix("cf:").unwrap_or(raw);
    numeric
        .parse::<u64>()
        .map_err(|_| format!("ID de CurseForge inválido: {}", id))
}

pub fn validate_curseforge_url(url: &str) -> Result<(), String> {
    if !url.starts_with("https://") {
        return Err("La URL de descarga debe usar HTTPS seguro".to_string());
    }
    let lower = url.to_ascii_lowercase();
    let is_trusted_cdn = lower.starts_with("https://edge.forgecdn.net/")
        || lower.starts_with("https://mediafilez.forgecdn.net/")
        || lower.starts_with("https://www.curseforge.com/")
        || lower.starts_with("https://curseforge.com/");
    if !is_trusted_cdn {
        return Err("Dominio no permitido: solo se admiten servidores CDN oficiales de CurseForge".to_string());
    }
    Ok(())
}

fn split_game_versions_and_loaders(items: &[String]) -> (Vec<String>, Vec<String>) {
    let mut game_versions = Vec::new();
    let mut loaders = Vec::new();
    let mut seen_loaders = HashSet::new();
    let mut seen_gv = HashSet::new();

    for entry in items {
        let lower = entry.trim().to_ascii_lowercase();
        if matches!(lower.as_str(), "fabric" | "forge" | "neoforge" | "quilt") {
            if seen_loaders.insert(lower.clone()) {
                loaders.push(lower);
            }
        } else if !entry.trim().is_empty() && seen_gv.insert(entry.clone()) {
            game_versions.push(entry.clone());
        }
    }
    (game_versions, loaders)
}

fn map_cf_file_to_version(f: &CfFile) -> ModrinthVersion {
    let (game_versions, loaders) = split_game_versions_and_loaders(&f.game_versions);
    let mut hashes = HashMap::new();
    for h in &f.hashes {
        if h.algo == 1 && !h.value.is_empty() {
            hashes.insert("sha1".to_string(), h.value.clone());
        }
    }
    let version_type = match f.release_type {
        1 => "release",
        2 => "beta",
        _ => "alpha",
    }
    .to_string();

    let version_number = if !f.display_name.trim().is_empty() {
        f.display_name.trim().to_string()
    } else {
        f.file_name.clone()
    };

    ModrinthVersion {
        id: format!("cf:{}", f.id),
        project_id: format!("cf:{}", f.mod_id),
        name: if f.display_name.is_empty() {
            f.file_name.clone()
        } else {
            f.display_name.clone()
        },
        version_number,
        game_versions,
        loaders,
        files: vec![ModrinthFile {
            url: f.download_url.clone().unwrap_or_default(),
            filename: f.file_name.clone(),
            primary: true,
            size: f.file_length,
            hashes,
        }],
        dependencies: Vec::new(),
        version_type,
        date_published: f.file_date.clone(),
    }
}

impl CurseForgeClient {
    /// Resolves the public CurseForge proxy base URL (Cloudflare Worker holding
    /// the API key server-side). Falls back to GhosttyLauncher's built-in public
    /// proxy unless explicitly overridden or disabled (`CURSEFORGE_PROXY_URL=off`).
    pub fn proxy_url() -> Option<String> {
        let cfg_proxy = crate::launcher::LauncherManager::load_config()
            .ok()
            .map(|c| c.curseforge_proxy_url.trim().to_string())
            .filter(|s| !s.is_empty());
        let candidate = match std::env::var("CURSEFORGE_PROXY_URL") {
            Ok(v) => {
                let t = v.trim();
                if t.eq_ignore_ascii_case("off") || t.eq_ignore_ascii_case("none") {
                    return None;
                }
                if !t.is_empty() {
                    t.to_string()
                } else {
                    cfg_proxy.unwrap_or_else(|| DEFAULT_CURSEFORGE_PROXY_URL.to_string())
                }
            }
            Err(_) => {
                if let Some(cp) = cfg_proxy {
                    if cp.eq_ignore_ascii_case("off") || cp.eq_ignore_ascii_case("none") {
                        return None;
                    }
                    cp
                } else {
                    option_env!("CURSEFORGE_PROXY_URL")
                        .map(str::trim)
                        .filter(|s| !s.is_empty())
                        .map(ToString::to_string)
                        .unwrap_or_else(|| DEFAULT_CURSEFORGE_PROXY_URL.to_string())
                }
            }
        };
        let trimmed = candidate.trim().trim_end_matches('/').to_string();
        if validate_download_url(&trimmed, &[]).is_ok() {
            Some(trimmed)
        } else {
            None
        }
    }

    /// Resolves the CurseForge Core API key from runtime environment (`CURSEFORGE_API_KEY`)
    /// or user-configured BYOK in `config.json`. Never embedded at compile time.
    pub fn api_key() -> Option<String> {
        if let Ok(runtime) = std::env::var("CURSEFORGE_API_KEY") {
            let trimmed = runtime.trim();
            if !trimmed.is_empty() {
                return Some(trimmed.to_string());
            }
        }
        if let Ok(cfg) = crate::launcher::LauncherManager::load_config() {
            let trimmed = cfg.curseforge_api_key.trim();
            if !trimmed.is_empty() {
                return Some(trimmed.to_string());
            }
        }
        None
    }

    /// Returns true if either a public proxy URL or a runtime/BYOK API key is configured.
    pub fn is_configured() -> bool {
        Self::api_key().is_some() || Self::proxy_url().is_some()
    }

    /// Resolves `(base_url, optional_api_key)`. Personal BYOK key takes precedence when set,
    /// otherwise uses the built-in Cloudflare proxy so public builds work out of the box.
    fn api_endpoint(reason: &str) -> Result<(String, Option<String>), String> {
        if let Some(key) = Self::api_key() {
            return Ok((CURSEFORGE_API_BASE.to_string(), Some(key)));
        }
        if let Some(proxy) = Self::proxy_url() {
            return Ok((proxy, None));
        }
        Err(format!(
            "Falta CURSEFORGE_PROXY_URL o CURSEFORGE_API_KEY para {reason}."
        ))
    }

    fn apply_auth(req: reqwest::RequestBuilder, api_key: Option<&str>) -> reqwest::RequestBuilder {
        let req = req.header("Accept", "application/json");
        match api_key {
            Some(key) => req.header("x-api-key", key),
            None => req,
        }
    }

    pub async fn search_mods(
        query: &str,
        loader: Option<&str>,
        mc_version: Option<&str>,
        project_type: &str,
        limit: u32,
        offset: u32,
        sort_by: &str,
    ) -> Result<ModrinthSearchResponse, String> {
        let (base_url, key) = Self::api_endpoint("consultar CurseForge")?;
        let client = crate::shared_http_client()?;

        let page_size = limit.clamp(1, 50);
        let class_id = class_id_for_project_type(project_type);
        let sort_field = sort_field_for(sort_by);

        let mut url = format!(
            "{}/mods/search?gameId={}&classId={}&sortField={}&sortOrder=desc&pageSize={}&index={}",
            base_url, MINECRAFT_GAME_ID, class_id, sort_field, page_size, offset
        );
        if !query.trim().is_empty() {
            url.push_str(&format!("&searchFilter={}", url_encode(query.trim())));
        }
        if let Some(ver) = mc_version.map(str::trim).filter(|s| !s.is_empty()) {
            url.push_str(&format!("&gameVersion={}", url_encode(ver)));
        }
        if !matches!(project_type, "resourcepack" | "shader") {
            if let Some(loader_id) = loader.and_then(mod_loader_type_id) {
                url.push_str(&format!("&modLoaderType={}", loader_id));
            }
        }

        let res = send_with_backoff(|| Self::apply_auth(client.get(&url), key.as_deref()))
            .await
            .map_err(|e| format!("Error conectando con CurseForge: {}", e))?;

        if !res.status().is_success() {
            let status = res.status();
            let body = res.text().await.unwrap_or_default();
            return Err(format!("CurseForge API ({}): {}", status, body));
        }

        let parsed: CfListResponse<CfMod> = res
            .json()
            .await
            .map_err(|e| format!("Error leyendo respuesta de CurseForge: {}", e))?;

        let pagination = parsed.pagination.unwrap_or_default();
        let hits = parsed
            .data
            .into_iter()
            .map(|m| {
                let author = m
                    .authors
                    .first()
                    .map(|a| a.name.clone())
                    .filter(|s| !s.is_empty())
                    .unwrap_or_else(|| "CurseForge".to_string());

                let mut seen_cats = HashSet::new();
                let mut categories = Vec::new();
                for idx in &m.latest_files_indexes {
                    if let Some(name) = idx.mod_loader.and_then(loader_name_from_id) {
                        if seen_cats.insert(name.to_string()) {
                            categories.push(name.to_string());
                        }
                    }
                }
                for c in &m.categories {
                    let lower = c.name.trim().to_ascii_lowercase();
                    if !lower.is_empty() && seen_cats.insert(lower.clone()) {
                        categories.push(lower);
                    }
                }

                let mut seen_gv = HashSet::new();
                let mut versions = Vec::new();
                for idx in &m.latest_files_indexes {
                    let gv = idx.game_version.trim();
                    if !gv.is_empty() && seen_gv.insert(gv.to_string()) {
                        versions.push(gv.to_string());
                    }
                }

                let icon_url = m.logo.and_then(|l| l.thumbnail_url.or(l.url));
                ModrinthSearchHit {
                    project_id: format!("cf:{}", m.id),
                    project_type: project_type.to_string(),
                    slug: m.slug,
                    author,
                    title: m.name,
                    description: m.summary,
                    categories: categories.clone(),
                    display_categories: Some(categories),
                    versions,
                    downloads: m.download_count.max(0.0) as u64,
                    follows: m.thumbs_up_count.max(0.0) as u64,
                    icon_url,
                    date_created: m.date_created,
                    date_modified: m.date_modified,
                    latest_version: m.main_file_id.map(|id| format!("cf:{}", id)),
                    license: "CurseForge".to_string(),
                }
            })
            .collect();

        Ok(ModrinthSearchResponse {
            hits,
            offset: pagination.index,
            limit: if pagination.page_size > 0 {
                pagination.page_size
            } else {
                page_size
            },
            total_hits: pagination.total_count,
        })
    }

    pub async fn get_project_versions(
        project_id: &str,
        loader: Option<&str>,
        mc_version: Option<&str>,
    ) -> Result<Vec<ModrinthVersion>, String> {
        let mod_id = strip_cf_prefix(project_id)?;
        let (base_url, key) = Self::api_endpoint("consultar versiones de CurseForge")?;
        let client = crate::shared_http_client()?;

        let mut url = format!("{}/mods/{}/files?pageSize=30", base_url, mod_id);
        if let Some(ver) = mc_version.map(str::trim).filter(|s| !s.is_empty()) {
            url.push_str(&format!("&gameVersion={}", url_encode(ver)));
        }
        if let Some(loader_id) = loader.and_then(mod_loader_type_id) {
            url.push_str(&format!("&modLoaderType={}", loader_id));
        }

        let res = send_with_backoff(|| Self::apply_auth(client.get(&url), key.as_deref()))
            .await
            .map_err(|e| format!("Error consultando versiones en CurseForge: {}", e))?;

        if !res.status().is_success() {
            let status = res.status();
            let body = res.text().await.unwrap_or_default();
            return Err(format!("CurseForge API ({}): {}", status, body));
        }

        let parsed: CfListResponse<CfFile> = res
            .json()
            .await
            .map_err(|e| format!("Error leyendo archivos de CurseForge: {}", e))?;

        Ok(parsed.data.iter().map(map_cf_file_to_version).collect())
    }

    pub async fn resolve_download_url(mod_id: u64, file_id: u64) -> Result<String, String> {
        let (base_url, key) = Self::api_endpoint("obtener URL de descarga")?;
        let client = crate::shared_http_client()?;
        let url = format!(
            "{}/mods/{}/files/{}/download-url",
            base_url, mod_id, file_id
        );
        let res = Self::apply_auth(client.get(&url), key.as_deref())
            .send()
            .await
            .map_err(|e| format!("Error resolviendo URL de CurseForge: {}", e))?;

        if !res.status().is_success() {
            return Err(
                "El autor restringió las descargas externas de este archivo en CurseForge."
                    .to_string(),
            );
        }

        let parsed: CfSingleResponse<String> = res
            .json()
            .await
            .map_err(|e| format!("Respuesta inválida al resolver descarga: {}", e))?;
        if parsed.data.trim().is_empty() {
            return Err(
                "El autor restringió las descargas externas de este archivo en CurseForge."
                    .to_string(),
            );
        }
        Ok(parsed.data)
    }

    pub async fn get_files_batch(file_ids: &[u64]) -> Result<Vec<CfFile>, String> {
        if file_ids.is_empty() {
            return Ok(Vec::new());
        }
        let (base_url, key) = Self::api_endpoint("resolver mods de CurseForge")?;
        let client = crate::shared_http_client()?;
        let url = format!("{}/mods/files", base_url);
        let mut all_files = Vec::new();

        for chunk in file_ids.chunks(500) {
            let body = serde_json::json!({ "fileIds": chunk });
            let res = Self::apply_auth(client.post(&url), key.as_deref())
                .json(&body)
                .send()
                .await
                .map_err(|e| format!("Error consultando lote de CurseForge: {}", e))?;

            if !res.status().is_success() {
                let status = res.status();
                let txt = res.text().await.unwrap_or_default();
                return Err(format!("CurseForge batch API ({}): {}", status, txt));
            }
            let parsed: CfListResponse<CfFile> = res
                .json()
                .await
                .map_err(|e| format!("Error leyendo lote de CurseForge: {}", e))?;
            all_files.extend(parsed.data);
        }
        Ok(all_files)
    }

    pub async fn resolve_modpack_files(file_ids: &[u64]) -> Result<Vec<ModpackFile>, String> {
        if file_ids.is_empty() {
            return Ok(Vec::new());
        }
        let files = Self::get_files_batch(file_ids).await?;
        let mut out = Vec::with_capacity(files.len());
        for f in files {
            let Some(url) = f.download_url.clone().filter(|u| !u.trim().is_empty()) else {
                continue;
            };
            if validate_curseforge_url(&url).is_err() || f.file_name.trim().is_empty() {
                continue;
            }
            let mut hashes = HashMap::new();
            for h in f.hashes {
                if h.algo == 1 && !h.value.is_empty() {
                    hashes.insert("sha1".to_string(), h.value);
                }
            }
            out.push(ModpackFile {
                path: format!("mods/{}", f.file_name.trim()),
                hashes,
                downloads: vec![url],
                file_size: f.file_length,
            });
        }
        Ok(out)
    }

    pub async fn install_content_file(
        instance_id: &str,
        project_id: &str,
        file_id: Option<&str>,
        project_type: &str,
        download_url: &str,
        filename: &str,
    ) -> Result<ModFileInfo, String> {
        let clean_filename = validate_single_segment(filename)?;

        let resolved_url = if !download_url.trim().is_empty() {
            download_url.trim().to_string()
        } else {
            let mod_id = strip_cf_prefix(project_id)?;
            let fid = strip_cf_prefix(file_id.unwrap_or_default())?;
            Self::resolve_download_url(mod_id, fid).await?
        };
        validate_curseforge_url(&resolved_url)?;

        let target_dir: PathBuf = match project_type.trim().to_ascii_lowercase().as_str() {
            "resourcepack" => InstanceManager::get_instance_dir(instance_id)?.join("resourcepacks"),
            "shader" | "shaderpack" => {
                InstanceManager::get_instance_dir(instance_id)?.join("shaderpacks")
            }
            _ => InstanceManager::get_mods_dir(instance_id)?,
        };
        fs::create_dir_all(&target_dir).map_err(|e| e.to_string())?;

        let _guard = crate::security::acquire_instance_lock(instance_id).await;
        let final_path = target_dir.join(clean_filename);
        let policy = DownloadPolicy::allowlist(
            &[
                "edge.forgecdn.net",
                "mediafilez.forgecdn.net",
                "www.curseforge.com",
                "curseforge.com",
            ],
            512 * 1024 * 1024,
        );
        let total_size = download_verified_to_file(
            &policy,
            &resolved_url,
            None::<&ExpectedHash>,
            &final_path,
        )
        .await?;

        if let (Ok(mod_id_num), Some(fid_str)) = (strip_cf_prefix(project_id), file_id) {
            if let Ok(fid_num) = strip_cf_prefix(fid_str) {
                if let Ok(inst_dir) = InstanceManager::get_instance_dir(instance_id) {
                    let manifest_path = inst_dir.join(".ghostty-cf-manifest.json");
                    let mut entries: Vec<serde_json::Value> = fs::read_to_string(&manifest_path)
                        .ok()
                        .and_then(|raw| serde_json::from_str(&raw).ok())
                        .unwrap_or_default();
                    entries.retain(|e| {
                        e.get("filename").and_then(|v| v.as_str()) != Some(clean_filename)
                    });
                    entries.push(serde_json::json!({
                        "projectID": mod_id_num,
                        "fileID": fid_num,
                        "filename": clean_filename,
                        "required": true
                    }));
                    let _ = crate::security::atomic_write_json(&manifest_path, &entries, None);
                }
            }
        }

        Ok(ModFileInfo {
            filename: clean_filename.to_string(),
            enabled: true,
            size: total_size,
            icon: None,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn maps_project_types_and_loaders() {
        assert_eq!(class_id_for_project_type("mod"), 6);
        assert_eq!(class_id_for_project_type("modpack"), 4471);
        assert_eq!(class_id_for_project_type("resourcepack"), 12);
        assert_eq!(class_id_for_project_type("shader"), 6552);

        assert_eq!(mod_loader_type_id("forge"), Some(1));
        assert_eq!(mod_loader_type_id("fabric"), Some(4));
        assert_eq!(mod_loader_type_id("quilt"), Some(5));
        assert_eq!(mod_loader_type_id("neoforge"), Some(6));
        assert_eq!(mod_loader_type_id("vanilla"), None);
    }

    #[test]
    fn strips_cf_prefix_and_validates_urls() {
        assert_eq!(strip_cf_prefix("cf:238222").unwrap(), 238222);
        assert_eq!(strip_cf_prefix("238222").unwrap(), 238222);
        assert!(strip_cf_prefix("bad-id").is_err());

        assert!(validate_curseforge_url(
            "https://edge.forgecdn.net/files/5123/456/jei-1.20.4.jar"
        )
        .is_ok());
        assert!(validate_curseforge_url(
            "https://mediafilez.forgecdn.net/files/5123/456/pack.zip"
        )
        .is_ok());
        assert!(validate_curseforge_url("http://edge.forgecdn.net/files/1/2/mod.jar").is_err());
        assert!(validate_curseforge_url("https://evil.example.com/mod.jar").is_err());
    }

    #[test]
    fn maps_cf_file_with_null_download_url() {
        let raw = serde_json::json!({
            "id": 999888,
            "modId": 238222,
            "displayName": "jei-1.20.4-forge-17.3.0.49.jar",
            "fileName": "jei-1.20.4-forge-17.3.0.49.jar",
            "releaseType": 1,
            "fileDate": "2024-03-10T12:00:00Z",
            "fileLength": 1450000,
            "downloadUrl": null,
            "gameVersions": ["1.20.4", "Forge", "NeoForge"],
            "hashes": [{"value": "abc123", "algo": 1}]
        });
        let cf_file: CfFile = serde_json::from_value(raw).unwrap();
        let ver = map_cf_file_to_version(&cf_file);
        assert_eq!(ver.id, "cf:999888");
        assert_eq!(ver.project_id, "cf:238222");
        assert_eq!(ver.loaders, vec!["forge", "neoforge"]);
        assert_eq!(ver.game_versions, vec!["1.20.4"]);
        assert_eq!(ver.files[0].url, "");
        assert_eq!(ver.files[0].hashes.get("sha1").map(String::as_str), Some("abc123"));
    }

    #[test]
    fn compiles_with_api_key_from_env_when_present() {
        if let Some(k) = CurseForgeClient::api_key() {
            assert!(k.starts_with("$2a$10$") || k.len() >= 10);
        }
    }
}
