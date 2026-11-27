//! Integración aislada para Minecraft Horizon (`horizon-rust/horizon`).
//!
//! Mantiene Horizon completamente desacoplado de `engine.rs` (JVM), gestionando:
//! - Sincronización de releases oficiales en GitHub (`horizon-rust/horizon`) con fallback local.
//! - Descarga y verificación SHA-256 estricta mediante `SHA256SUMS` del release resuelto.
//! - Extracción segura (anti zip-slip / tar-slip) y limpieza de quarantine en macOS.
//! - Verificación/instalación de Java 25, preparación idempotente de recursos Mojang (`horizon-prepare`)
//!   y lanzamiento de `horizon-client` conectado al ciclo de vida compartido de Ghostty.

use crate::accounts::AccountManager;
use crate::engine::GameEngine;
use crate::events::{EventSink, SharedEventSink};
use crate::instances::InstanceManager;
use crate::java::JavaDetector;
use crate::launcher::LauncherManager;
use crate::models::Instance;
use crate::versions::VersionFetcher;
use futures_util::StreamExt;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use sha1::Sha1;
use sha2::{Digest, Sha256};
use std::collections::HashSet;
use std::fs::{self, File};
use std::io::{BufRead, BufReader, Write};
use std::path::{Component, Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::OnceLock;
use uuid::Uuid;

const HORIZON_RELEASES_API: &str =
    "https://api.github.com/repos/horizon-rust/horizon/releases?per_page=10";
const MAX_HORIZON_EXTRACT_BYTES: u64 = 1024 * 1024 * 1024;
static HORIZON_PREPARE_LOCK: OnceLock<tokio::sync::Mutex<()>> = OnceLock::new();

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HorizonReleaseSummary {
    pub tag_name: String,
    pub title: String,
    pub published_at: Option<String>,
    pub summary: String,
    pub html_url: String,
    pub prerelease: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HorizonStatus {
    pub ready_state: String, // "ready" | "needs_download" | "error"
    pub installed: bool,
    pub release_tag: String,
    pub published_at: Option<String>,
    pub update_available: bool,
    pub target_mc_version: String,
    pub required_java_major: u32,
    pub platform_asset: Option<String>,
    pub cached_local_sha256: Option<String>,
    pub remote_sha256: Option<String>,
    pub java_installed_path: Option<String>,
    pub offline: bool,
    pub warning: Option<String>,
    #[serde(default)]
    pub recent_releases: Vec<HorizonReleaseSummary>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
struct HorizonCacheState {
    pub release_tag: String,
    pub published_at: Option<String>,
    pub asset_name: String,
    pub asset_url: String,
    pub remote_sha256: String,
    pub target_mc_version: String,
    pub required_java_major: u32,
    pub fetched_at: String,
    #[serde(default)]
    pub recent_releases: Vec<HorizonReleaseSummary>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
struct InstalledHorizonManifest {
    pub release_tag: String,
    pub sha256: String,
    pub target_mc_version: String,
    pub required_java_major: u32,
    pub prepared_ok: bool,
}

#[derive(Debug, Deserialize)]
struct GithubAsset {
    name: String,
    browser_download_url: String,
}

#[derive(Debug, Deserialize)]
struct GithubRelease {
    tag_name: String,
    #[serde(default)]
    name: Option<String>,
    #[serde(default)]
    published_at: Option<String>,
    #[serde(default)]
    body: Option<String>,
    #[serde(default)]
    html_url: Option<String>,
    #[serde(default)]
    prerelease: bool,
    assets: Vec<GithubAsset>,
}

struct LaunchApiSpec {
    minecraft: Option<String>,
    java_major: Option<u32>,
    options: HashSet<String>,
}

impl LaunchApiSpec {
    fn has(&self, flag: &str) -> bool {
        self.options.contains(flag)
    }
}

struct HorizonMojangPaths {
    version_json: PathBuf,
    client_jar: PathBuf,
    server_jar: PathBuf,
    libraries_dir: PathBuf,
    assets_dir: PathBuf,
}

pub struct HorizonManager;

impl HorizonManager {
    fn http_client() -> Result<reqwest::Client, String> {
        crate::shared_http_client()
    }

    fn platform_asset_name() -> Result<&'static str, String> {
        #[cfg(all(target_os = "linux", target_arch = "x86_64"))]
        {
            return Ok("horizon-linux-x86_64.tar.gz");
        }
        #[cfg(all(target_os = "windows", target_arch = "x86_64"))]
        {
            return Ok("horizon-windows-x64.zip");
        }
        #[cfg(all(target_os = "macos", target_arch = "aarch64"))]
        {
            return Ok("horizon-macos-arm64.zip");
        }
        #[cfg(all(target_os = "macos", target_arch = "x86_64"))]
        {
            return Ok("horizon-macos-x64.zip");
        }
        #[allow(unreachable_code)]
        Err(format!(
            "Arquitectura no soportada actualmente por Horizon Rust ({}/{}).",
            std::env::consts::OS,
            std::env::consts::ARCH
        ))
    }

    fn binary_name(base: &str) -> String {
        if cfg!(windows) {
            format!("{base}.exe")
        } else {
            base.to_string()
        }
    }

    fn horizon_current_dir() -> Result<PathBuf, String> {
        Ok(LauncherManager::get_root_dir()?
            .join("horizon")
            .join("current"))
    }

    fn horizon_prepared_dir(mc_version: &str) -> Result<PathBuf, String> {
        Ok(LauncherManager::get_root_dir()?
            .join("horizon")
            .join("prepared")
            .join(mc_version))
    }

    fn query_launch_api(bin: &Path, cwd: &Path) -> Option<LaunchApiSpec> {
        let out = Command::new(bin)
            .current_dir(cwd)
            .arg("--launch-api")
            .output()
            .ok()?;
        if !out.status.success() {
            return None;
        }
        let json: Value = serde_json::from_slice(&out.stdout).ok()?;
        let minecraft = json
            .get("minecraft")
            .and_then(|v| v.as_str())
            .map(ToString::to_string);
        let java_major = json
            .get("java_major")
            .and_then(|v| v.as_u64())
            .map(|v| v as u32);
        let mut options = HashSet::new();
        if let Some(arr) = json.get("options").and_then(|v| v.as_array()) {
            for item in arr {
                if let Some(name) = item.get("name").and_then(|v| v.as_str()) {
                    options.insert(name.to_string());
                }
            }
        }
        Some(LaunchApiSpec {
            minecraft,
            java_major,
            options,
        })
    }

    fn is_prepared_complete(
        prep_bin: &Path,
        current_dir: &Path,
        prepared_dir: &Path,
        mc_version: &str,
    ) -> bool {
        if !prep_bin.is_file() {
            return false;
        }
        if let Some(spec) = Self::query_launch_api(prep_bin, current_dir) {
            if spec.has("--check") {
                let mut cmd = Command::new(prep_bin);
                cmd.current_dir(current_dir).arg("--check");
                if spec.has("--output") {
                    cmd.args(["--output", &prepared_dir.to_string_lossy()]);
                }
                if let Ok(status) = cmd.status() {
                    return status.success();
                }
            }
        }
        prepared_dir.join("horizon-prepare.json").is_file()
            || current_dir
                .join(".local")
                .join("horizon-client")
                .join(mc_version)
                .is_dir()
    }

    fn cache_state_path() -> Result<PathBuf, String> {
        Ok(LauncherManager::get_root_dir()?
            .join("caches")
            .join("horizon_state.json"))
    }

    fn load_cache_state() -> Option<HorizonCacheState> {
        let path = Self::cache_state_path().ok()?;
        let content = fs::read_to_string(path).ok()?;
        serde_json::from_str(&content).ok()
    }

    fn save_cache_state(state: &HorizonCacheState) -> Result<(), String> {
        let path = Self::cache_state_path()?;
        crate::security::atomic_write_json(&path, state, None)
    }

    fn load_installed_manifest(current_dir: &Path) -> Option<InstalledHorizonManifest> {
        let path = current_dir.join(".ghostty-horizon-manifest.json");
        let content = fs::read_to_string(path).ok()?;
        serde_json::from_str(&content).ok()
    }

    fn save_installed_manifest(
        current_dir: &Path,
        manifest: &InstalledHorizonManifest,
    ) -> Result<(), String> {
        let path = current_dir.join(".ghostty-horizon-manifest.json");
        crate::security::atomic_write_json(&path, manifest, None)
    }

    fn has_javac(java_bin: &Path) -> bool {
        JavaDetector::has_javac_for_java(java_bin)
    }

    fn select_preferred_jdk(
        configured_java: Option<&str>,
        detected: Vec<crate::models::SystemJavaInfo>,
        min_major: u32,
    ) -> Option<String> {
        if let Some(cfg_path) = configured_java {
            let trimmed = cfg_path.trim();
            if !trimmed.is_empty() && trimmed != "java" {
                if let Some(info) = JavaDetector::probe(Path::new(trimmed)) {
                    if info.is_valid && info.has_javac && info.major_version >= min_major {
                        return Some(info.path);
                    }
                }
            }
        }

        Self::pick_jdk_from_list(detected, min_major)
    }

    fn pick_jdk_from_list(mut candidates: Vec<crate::models::SystemJavaInfo>, min_major: u32) -> Option<String> {
        candidates.sort_by_key(|r| r.major_version);
        if let Some(exact_jdk) = candidates
            .iter()
            .find(|r| r.major_version == min_major && (r.has_javac || Self::has_javac(Path::new(&r.path))))
        {
            return Some(exact_jdk.path.clone());
        }
        if let Some(higher_jdk) = candidates
            .iter()
            .find(|r| r.major_version >= min_major && (r.has_javac || Self::has_javac(Path::new(&r.path))))
        {
            return Some(higher_jdk.path.clone());
        }
        None
    }

    fn find_java_at_least(min_major: u32) -> Option<String> {
        let configured = LauncherManager::load_config().ok().map(|c| c.java_path);
        let candidates = JavaDetector::detect();
        Self::select_preferred_jdk(configured.as_deref(), candidates, min_major)
    }

    fn parse_research_lock(current_dir: &Path) -> Option<(String, u32, String, String)> {
        let lock_path = current_dir.join("research-lock.json");
        let raw = fs::read_to_string(lock_path).ok()?;
        let json: Value = serde_json::from_str(&raw).ok()?;
        let mc = json.get("minecraft")?;
        let version = mc.get("version")?.as_str()?.to_string();
        let java_major = mc
            .get("java_major")
            .and_then(|v| v.as_u64())
            .unwrap_or(25) as u32;
        let client_sha1 = mc
            .get("client_sha1")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let server_sha1 = mc
            .get("server_sha1")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        Some((version, java_major, client_sha1, server_sha1))
    }

    pub(crate) fn summarize_release_notes(body: Option<&str>) -> String {
        let Some(raw) = body else {
            return String::new();
        };
        let mut lines: Vec<String> = Vec::new();
        for line in raw.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty()
                || trimmed.starts_with("![")
                || trimmed.starts_with("<img")
                || trimmed.starts_with("http://")
                || trimmed.starts_with("https://")
                || trimmed.starts_with("```")
                || trimmed.contains("SHA256")
            {
                continue;
            }
            // Strip markdown formatting noise and inline URLs while keeping readable release highlights.
            let no_md = trimmed
                .trim_start_matches('#')
                .trim()
                .trim_start_matches("- ")
                .trim_start_matches("* ")
                .replace("**", "")
                .replace('`', "");
            let mut plain = String::with_capacity(no_md.len());
            let mut rest = no_md.as_str();
            while let Some(open_br) = rest.find('[') {
                plain.push_str(&rest[..open_br]);
                let after_open = &rest[open_br + 1..];
                if let Some(close_br) = after_open.find("](") {
                    let link_label = &after_open[..close_br];
                    let after_paren = &after_open[close_br + 2..];
                    if let Some(close_par) = after_paren.find(')') {
                        plain.push_str(link_label);
                        rest = &after_paren[close_par + 1..];
                        continue;
                    }
                }
                plain.push('[');
                rest = after_open;
            }
            plain.push_str(rest);

            let cleaned = plain.trim();
            if cleaned.is_empty()
                || cleaned.eq_ignore_ascii_case("assets")
                || cleaned.eq_ignore_ascii_case("downloads")
            {
                continue;
            }
            lines.push(cleaned.to_string());
            if lines.len() >= 2 {
                break;
            }
        }
        let joined = lines.join(" · ");
        if joined.chars().count() > 165 {
            let truncated: String = joined.chars().take(162).collect();
            format!("{truncated}…")
        } else {
            joined
        }
    }

    pub(crate) fn parse_sha256sums(body: &str, target_filename: &str) -> Option<String> {
        for line in body.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() {
                continue;
            }
            let mut parts = trimmed.split_whitespace();
            let hash = parts.next()?;
            let name_raw = parts.next()?;
            let name = name_raw.trim_start_matches('*');
            if name == target_filename && hash.len() == 64 && hash.chars().all(|c| c.is_ascii_hexdigit()) {
                return Some(hash.to_ascii_lowercase());
            }
        }
        None
    }

    async fn fetch_remote_release(asset_name: &str) -> Result<HorizonCacheState, String> {
        let client = Self::http_client()?;
        let resp = client
            .get(HORIZON_RELEASES_API)
            .send()
            .await
            .map_err(|e| format!("Sin conexión con GitHub Releases de Horizon: {e}"))?;

        if resp.status().as_u16() == 403 || resp.status().as_u16() == 429 {
            return Err("Límite de API de GitHub alcanzado al consultar Horizon.".to_string());
        }
        if !resp.status().is_success() {
            return Err(format!("GitHub respondió {} para Horizon", resp.status()));
        }

        let releases: Vec<GithubRelease> = resp
            .json()
            .await
            .map_err(|e| format!("JSON inválido desde releases de Horizon: {e}"))?;

        let selected = releases
            .iter()
            .find(|r| {
                !r.tag_name.starts_with("launcher@")
                    && r.tag_name == "nightly"
                    && r.assets.iter().any(|a| a.name == asset_name)
            })
            .or_else(|| {
                releases.iter().find(|r| {
                    !r.tag_name.starts_with("launcher@")
                        && r.assets.iter().any(|a| a.name == asset_name)
                })
            })
            .ok_or_else(|| {
                format!("No se encontró ningún build compatible ({asset_name}) en horizon-rust/horizon")
            })?;

        let target_asset = selected
            .assets
            .iter()
            .find(|a| a.name == asset_name)
            .ok_or("Asset de plataforma ausente")?;
        let sums_asset = selected
            .assets
            .iter()
            .find(|a| a.name == "SHA256SUMS")
            .ok_or("Archivo SHA256SUMS ausente en el release de Horizon")?;

        let sums_text = client
            .get(&sums_asset.browser_download_url)
            .send()
            .await
            .map_err(|e| format!("Error descargando SHA256SUMS de Horizon: {e}"))?
            .text()
            .await
            .map_err(|e| format!("Error leyendo SHA256SUMS de Horizon: {e}"))?;

        let expected_sha256 = Self::parse_sha256sums(&sums_text, asset_name)
            .ok_or_else(|| format!("SHA-256 no encontrado para {asset_name} en SHA256SUMS"))?;

        let (cached_ver, cached_java) = Self::horizon_current_dir()
            .ok()
            .and_then(|d| Self::parse_research_lock(&d))
            .map(|(v, j, _, _)| (v, j))
            .or_else(|| Self::load_cache_state().map(|c| (c.target_mc_version, c.required_java_major)))
            .unwrap_or_else(|| ("26.3".to_string(), 25));

        let recent_releases: Vec<HorizonReleaseSummary> = releases
            .iter()
            .filter(|r| !r.tag_name.starts_with("launcher@"))
            .take(5)
            .map(|r| {
                let title = r
                    .name
                    .as_deref()
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .unwrap_or(&r.tag_name)
                    .to_string();
                let html_url = r
                    .html_url
                    .as_deref()
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(ToString::to_string)
                    .unwrap_or_else(|| {
                        format!(
                            "https://github.com/horizon-rust/horizon/releases/tag/{}",
                            r.tag_name
                        )
                    });
                HorizonReleaseSummary {
                    tag_name: r.tag_name.clone(),
                    title,
                    published_at: r.published_at.clone(),
                    summary: Self::summarize_release_notes(r.body.as_deref()),
                    html_url,
                    prerelease: r.prerelease,
                }
            })
            .collect();

        let state = HorizonCacheState {
            release_tag: selected.tag_name.clone(),
            published_at: selected.published_at.clone(),
            asset_name: target_asset.name.clone(),
            asset_url: target_asset.browser_download_url.clone(),
            remote_sha256: expected_sha256,
            target_mc_version: cached_ver,
            required_java_major: cached_java,
            fetched_at: chrono::Utc::now().to_rfc3339(),
            recent_releases,
        };
        let _ = Self::save_cache_state(&state);
        Ok(state)
    }

    pub async fn fetch_status() -> HorizonStatus {
        let asset_res = Self::platform_asset_name();
        let current_dir = Self::horizon_current_dir().ok();
        let client_bin = current_dir
            .as_ref()
            .map(|d| d.join(Self::binary_name("horizon-client")));
        let prep_bin = current_dir
            .as_ref()
            .map(|d| d.join(Self::binary_name("horizon-prepare")));
        let local_manifest = current_dir
            .as_ref()
            .and_then(|d| Self::load_installed_manifest(d));
        let local_lock = current_dir
            .as_ref()
            .and_then(|d| Self::parse_research_lock(d));

        let binaries_present = client_bin.as_ref().is_some_and(|p| p.is_file())
            && prep_bin.as_ref().is_some_and(|p| p.is_file());

        let asset_name = match asset_res {
            Ok(name) => name,
            Err(err) => {
                return HorizonStatus {
                    ready_state: "error".to_string(),
                    installed: false,
                    release_tag: "unsupported".to_string(),
                    published_at: None,
                    update_available: false,
                    target_mc_version: "26.3".to_string(),
                    required_java_major: 25,
                    platform_asset: None,
                    cached_local_sha256: None,
                    remote_sha256: None,
                    java_installed_path: None,
                    offline: false,
                    warning: Some(err),
                    recent_releases: Self::load_cache_state()
                        .map(|c| c.recent_releases)
                        .unwrap_or_default(),
                };
            }
        };

        let remote_result = Self::fetch_remote_release(asset_name).await;
        let cached_state = Self::load_cache_state();

        let (state, offline, remote_err) = match remote_result {
            Ok(s) => (Some(s), false, None),
            Err(err) => (cached_state, true, Some(err)),
        };

        let target_mc = local_lock
            .as_ref()
            .map(|l| l.0.clone())
            .or_else(|| state.as_ref().map(|s| s.target_mc_version.clone()))
            .filter(|v| !v.is_empty())
            .unwrap_or_else(|| "26.3".to_string());
        let java_major = local_lock
            .as_ref()
            .map(|l| l.1)
            .or_else(|| state.as_ref().map(|s| s.required_java_major))
            .filter(|&j| j > 0)
            .unwrap_or(25);

        let java_installed_path = Self::find_java_at_least(java_major);
        let local_sha = local_manifest.as_ref().map(|m| m.sha256.clone());
        let remote_sha = state.as_ref().map(|s| s.remote_sha256.clone());
        let update_available = match (&local_sha, &remote_sha) {
            (Some(l), Some(r)) => !l.eq_ignore_ascii_case(r),
            _ => !binaries_present,
        };

        let prepared_complete = match (&current_dir, &prep_bin) {
            (Some(cur), Some(prep)) if binaries_present => Self::horizon_prepared_dir(&target_mc)
                .map(|out| Self::is_prepared_complete(prep, cur, &out, &target_mc))
                .unwrap_or(false),
            _ => false,
        };

        let ready_state = if binaries_present
            && local_manifest.as_ref().is_some_and(|m| m.prepared_ok)
            && prepared_complete
        {
            "ready".to_string()
        } else if state.is_some() || binaries_present {
            "needs_download".to_string()
        } else {
            "error".to_string()
        };

        HorizonStatus {
            ready_state,
            installed: binaries_present,
            release_tag: state
                .as_ref()
                .map(|s| s.release_tag.clone())
                .unwrap_or_else(|| "nightly".to_string()),
            published_at: state.as_ref().and_then(|s| s.published_at.clone()),
            update_available,
            target_mc_version: target_mc,
            required_java_major: java_major,
            platform_asset: Some(asset_name.to_string()),
            cached_local_sha256: local_sha,
            remote_sha256: remote_sha,
            java_installed_path,
            offline,
            warning: remote_err,
            recent_releases: state
                .as_ref()
                .map(|s| s.recent_releases.clone())
                .unwrap_or_default(),
        }
    }

    pub async fn prepare_runtime(
        app: &dyn EventSink,
        allow_java_install: bool,
        force_update: bool,
    ) -> Result<HorizonStatus, String> {
        let _runtime_guard = HORIZON_PREPARE_LOCK
            .get_or_init(|| tokio::sync::Mutex::new(()))
            .lock()
            .await;

        let asset_name = Self::platform_asset_name()?;
        let current_dir = Self::horizon_current_dir()?;
        let root_dir = LauncherManager::get_root_dir()?;

        GameEngine::emit_progress(
            app,
            "Horizon: consultando release oficial",
            1,
            5,
            asset_name,
        );

        let remote_res = Self::fetch_remote_release(asset_name).await;
        let state = match remote_res {
            Ok(s) => Some(s),
            Err(err) => {
                if current_dir.join(Self::binary_name("horizon-client")).is_file() {
                    Self::load_cache_state()
                } else {
                    return Err(err);
                }
            }
        };

        let installed_manifest = Self::load_installed_manifest(&current_dir);
        let client_bin = current_dir.join(Self::binary_name("horizon-client"));
        let prep_bin = current_dir.join(Self::binary_name("horizon-prepare"));
        let binaries_present = client_bin.is_file() && prep_bin.is_file();

        let needs_archive_download = match (&state, &installed_manifest) {
            (Some(remote), Some(local)) => {
                !binaries_present || force_update || !remote.remote_sha256.eq_ignore_ascii_case(&local.sha256)
            }
            (Some(_), None) => true,
            (None, _) => !binaries_present,
        };

        if needs_archive_download {
            let remote = state.as_ref().ok_or(
                "No hay conexión para descargar Horizon y no existe una instalación local previa.",
            )?;
            GameEngine::emit_progress(
                app,
                "Horizon: descargando binario nativo Rust",
                2,
                5,
                &remote.asset_name,
            );
            GameEngine::emit_log(
                app,
                &format!(
                    "[Horizon] Descargando {} ({})...",
                    remote.asset_name, remote.release_tag
                ),
                "INFO",
            );

            let staging_root = root_dir
                .join("horizon")
                .join(format!("staging-{}", Uuid::new_v4()));
            fs::create_dir_all(&staging_root).map_err(|e| e.to_string())?;
            let archive_path = staging_root.join(&remote.asset_name);

            if let Err(e) = Self::download_and_verify_sha256(
                Some(app),
                &remote.asset_name,
                &remote.asset_url,
                &archive_path,
                &remote.remote_sha256,
            )
            .await
            {
                let _ = fs::remove_dir_all(&staging_root);
                return Err(e);
            }

            let extract_dir = staging_root.join("extracted");
            if let Err(e) = Self::extract_archive_safely(&archive_path, &extract_dir) {
                let _ = fs::remove_dir_all(&staging_root);
                return Err(e);
            }

            let resolved_root = Self::find_horizon_root_dir(&extract_dir).ok_or_else(|| {
                let _ = fs::remove_dir_all(&staging_root);
                "El archivo de Horizon no contiene los binarios esperados (horizon-client / horizon-prepare)."
                    .to_string()
            })?;

            if current_dir.exists() {
                let backup_dir = root_dir.join("horizon").join("backup-prev");
                let _ = fs::remove_dir_all(&backup_dir);
                if let Err(e) = fs::rename(&current_dir, &backup_dir) {
                    let _ = fs::remove_dir_all(&staging_root);
                    return Err(format!("No se pudo rotar la instalación anterior de Horizon: {e}"));
                }
                if let Err(e) = fs::rename(&resolved_root, &current_dir) {
                    let _ = fs::rename(&backup_dir, &current_dir);
                    let _ = fs::remove_dir_all(&staging_root);
                    return Err(format!("No se pudo instalar la nueva versión de Horizon: {e}"));
                }
                let _ = fs::remove_dir_all(&backup_dir);
            } else {
                if let Some(parent) = current_dir.parent() {
                    fs::create_dir_all(parent).map_err(|e| e.to_string())?;
                }
                fs::rename(&resolved_root, &current_dir)
                    .map_err(|e| format!("Error moviendo Horizon instalado: {e}"))?;
            }
            let _ = fs::remove_dir_all(&staging_root);

            Self::finalize_permissions(&current_dir);
        }

        let prep_api = Self::query_launch_api(&prep_bin, &current_dir);
        let (lock_ver, lock_java, client_sha1, server_sha1) =
            Self::parse_research_lock(&current_dir)
                .ok_or("Falta research-lock.json válido en la carpeta de Horizon")?;
        let mc_version = prep_api
            .as_ref()
            .and_then(|s| s.minecraft.clone())
            .filter(|v| !v.is_empty())
            .unwrap_or(lock_ver);
        let java_major = prep_api
            .as_ref()
            .and_then(|s| s.java_major)
            .filter(|&j| j > 0)
            .unwrap_or(lock_java);

        if let Some(mut cache) = state.clone() {
            cache.target_mc_version = mc_version.clone();
            cache.required_java_major = java_major;
            let _ = Self::save_cache_state(&cache);
        }

        // Verificar JDK >= java_major (con javac requerido por horizon-prepare).
        GameEngine::emit_progress(
            app,
            &format!("Horizon: verificando JDK {java_major}"),
            3,
            5,
            "Runtime JDK requerido por horizon-prepare",
        );
        let java_bin = match Self::find_java_at_least(java_major) {
            Some(path) => path,
            None => {
                if !allow_java_install {
                    return Err(format!(
                        "JAVA_REQUIRED:{java_major}:Horizon necesita Java JDK {java_major} (con javac) para preparar los recursos de Minecraft {mc_version}. Confirma la descarga para instalarlo automáticamente."
                    ));
                }
                GameEngine::emit_log(
                    app,
                    &format!("[Horizon] Descargando Java JDK {java_major} (Adoptium Temurin)..."),
                    "INFO",
                );
                let installed_java =
                    crate::java::adoptium::install_jdk_with_progress(java_major, Some(app)).await?;
                installed_java.path
            }
        };

        // Asegurar versión, librerías y assets completos de Mojang para mc_version
        GameEngine::emit_progress(
            app,
            &format!("Horizon: sincronizando Minecraft {mc_version}"),
            4,
            5,
            "Version JSON, client.jar, server.jar, librerías y assets",
        );
        let mojang =
            Self::ensure_mojang_resources(app, &root_dir, &mc_version, &client_sha1, &server_sha1)
                .await?;

        let current_sha = state
            .as_ref()
            .map(|s| s.remote_sha256.clone())
            .or_else(|| installed_manifest.as_ref().map(|m| m.sha256.clone()))
            .unwrap_or_default();
        let prepared_dir = Self::horizon_prepared_dir(&mc_version)?;
        let already_prepared = !force_update
            && installed_manifest.as_ref().is_some_and(|m| {
                m.prepared_ok && !current_sha.is_empty() && m.sha256.eq_ignore_ascii_case(&current_sha)
            })
            && Self::is_prepared_complete(&prep_bin, &current_dir, &prepared_dir, &mc_version);

        if !already_prepared {
            GameEngine::emit_progress(
                app,
                "Horizon: preparando texturas, datos y sonidos",
                5,
                100,
                "Ejecutando horizon-prepare",
            );
            if let Err(err) = Self::run_horizon_prepare(
                app,
                &current_dir,
                &prepared_dir,
                &mojang,
                &java_bin,
                &mc_version,
            ) {
                if let Some((fallback_url, expected_sha1)) =
                    Self::extract_horizon_manifest_url(&err, &mc_version)
                {
                    GameEngine::emit_log(
                        app,
                        &format!(
                            "[Horizon] Mojang actualizó {mc_version}.json; descargando manifiesto esperado por Horizon ({expected_sha1})..."
                        ),
                        "INFO",
                    );
                    GameEngine::emit_progress(
                        app,
                        &format!("Horizon: sincronizando manifiesto {mc_version}"),
                        10,
                        100,
                        "Obteniendo manifiesto compatible desde Mojang",
                    );
                    Self::sync_horizon_manifest_fallback(
                        &current_dir,
                        &mojang.version_json,
                        &mc_version,
                        &fallback_url,
                        &expected_sha1,
                    )
                    .await?;
                    Self::run_horizon_prepare(
                        app,
                        &current_dir,
                        &prepared_dir,
                        &mojang,
                        &java_bin,
                        &mc_version,
                    )?;
                } else {
                    return Err(err);
                }
            }
        }

        Self::save_installed_manifest(
            &current_dir,
            &InstalledHorizonManifest {
                release_tag: state
                    .as_ref()
                    .map(|s| s.release_tag.clone())
                    .unwrap_or_else(|| "nightly".to_string()),
                sha256: current_sha,
                target_mc_version: mc_version,
                required_java_major: java_major,
                prepared_ok: true,
            },
        )?;

        Ok(Self::fetch_status().await)
    }

    pub async fn launch_instance(app: SharedEventSink, instance: Instance) -> Result<String, String> {
        let _flight_guard = GameEngine::acquire_launch_flight()?;
        GameEngine::ensure_no_running_game()?;

        let mut status = Self::fetch_status().await;
        if status.ready_state != "ready" {
            status = Self::prepare_runtime(app.as_ref(), false, false).await?;
        }

        let current_dir = Self::horizon_current_dir()?;
        let client_bin = current_dir.join(Self::binary_name("horizon-client"));
        let prep_bin = current_dir.join(Self::binary_name("horizon-prepare"));
        if !client_bin.is_file() {
            return Err("El binario horizon-client no está disponible. Prepara Horizon primero.".to_string());
        }

        let target_mc = if status.target_mc_version.is_empty() {
            instance.mc_version.clone()
        } else {
            status.target_mc_version.clone()
        };
        let mut prepared_dir = Self::horizon_prepared_dir(&target_mc)?;
        if !Self::is_prepared_complete(&prep_bin, &current_dir, &prepared_dir, &target_mc) {
            let legacy_prepared = current_dir
                .join(".local")
                .join("horizon-client")
                .join(&target_mc);
            if legacy_prepared.is_dir() {
                prepared_dir = legacy_prepared;
            } else {
                return Err(format!(
                    "Los recursos preparados de Horizon ({}) no están completos. Ejecuta la preparación desde Nueva Estancia o Ajustes.",
                    prepared_dir.display()
                ));
            }
        }

        let instance_dir = InstanceManager::get_instance_dir(&instance.id)?;
        fs::create_dir_all(&instance_dir).map_err(|e| e.to_string())?;

        // Detección contractual oficial mediante `horizon-client --launch-api` (Launch API 0.1.0)
        let client_api = Self::query_launch_api(&client_bin, &current_dir);
        let supports = |flag: &str| -> bool {
            client_api
                .as_ref()
                .map(|api| api.has(flag))
                .unwrap_or_else(|| {
                    matches!(
                        flag,
                        "--resources" | "--game-dir" | "--home" | "--width" | "--height" | "--fullscreen"
                    )
                })
        };

        let mut cmd = Command::new(&client_bin);
        cmd.current_dir(&instance_dir);
        if supports("--resources") {
            cmd.args(["--resources", &prepared_dir.to_string_lossy()]);
        }
        if supports("--game-dir") {
            cmd.args(["--game-dir", &instance_dir.to_string_lossy()]);
        }
        if supports("--home") {
            cmd.args(["--home", &instance_dir.to_string_lossy()]);
        }
        if let Some(res) = &instance.resolution {
            if supports("--width") {
                if let Some(w) = res.get("width").and_then(|v| v.as_u64()) {
                    cmd.args(["--width", &w.to_string()]);
                }
            }
            if supports("--height") {
                if let Some(h) = res.get("height").and_then(|v| v.as_u64()) {
                    cmd.args(["--height", &h.to_string()]);
                }
            }
            if supports("--fullscreen")
                && res.get("fullscreen").and_then(|v| v.as_bool()).unwrap_or(false)
            {
                cmd.arg("--fullscreen");
            }
        }

        let mut session_payload: Option<String> = None;
        if supports("--session-stdin") {
            if let Ok(accounts) = AccountManager::load_accounts() {
                if let Some(active) = accounts.into_iter().find(|a| a.is_active) {
                    if active.account_type.eq_ignore_ascii_case("Microsoft") {
                        match AccountManager::ensure_access_token(&active.id).await {
                            Ok(token) => {
                                let json = serde_json::json!({
                                    "name": active.username,
                                    "uuid": active.uuid,
                                    "access_token": token,
                                    "user_type": "msa",
                                });
                                session_payload = Some(json.to_string());
                                cmd.arg("--session-stdin");
                                cmd.stdin(Stdio::piped());
                            }
                            Err(err) => {
                                GameEngine::emit_log(
                                    app.as_ref(),
                                    &format!("[Horizon] No se pudo renovar la sesión Microsoft: {err}"),
                                    "WARN",
                                );
                            }
                        }
                    } else {
                        GameEngine::emit_log(
                            app.as_ref(),
                            "[Horizon] Aviso: Horizon requiere cuenta Microsoft propietaria para servidores en línea; iniciando sin sesión MSA.",
                            "WARN",
                        );
                    }
                }
            }
        }

        for (k, v) in &instance.env_vars {
            let upper = k.to_ascii_uppercase();
            if upper == "LD_PRELOAD" || upper == "DYLD_INSERT_LIBRARIES" {
                continue;
            }
            cmd.env(k, v);
        }

        cmd.stdout(Stdio::piped());
        cmd.stderr(Stdio::piped());

        GameEngine::emit_log(
            app.as_ref(),
            &format!(
                "[Horizon] Iniciando cliente nativo Rust para '{}' (MC {}, recursos: {})",
                instance.name,
                target_mc,
                prepared_dir.display()
            ),
            "INFO",
        );

        let mut child = cmd
            .spawn()
            .map_err(|e| format!("Error iniciando horizon-client: {e}"))?;

        if let Some(payload) = session_payload {
            if let Some(mut stdin_handle) = child.stdin.take() {
                let _ = stdin_handle.write_all(payload.as_bytes());
                let _ = stdin_handle.flush();
                // Soltar stdin_handle cierra el descriptor e indica EOF a `--session-stdin`.
            }
        }

        GameEngine::attach_and_track_child(app, &instance, instance_dir, child)
    }

    async fn download_and_verify_sha256(
        app: Option<&dyn EventSink>,
        label: &str,
        url: &str,
        dest: &Path,
        expected_sha256: &str,
    ) -> Result<(), String> {
        let client = Self::http_client()?;

        let resp = client
            .get(url)
            .timeout(std::time::Duration::from_secs(600))
            .send()
            .await
            .map_err(|e| format!("Error descargando paquete de Horizon: {e}"))?;
        if !resp.status().is_success() {
            return Err(format!("Descarga de Horizon fallida con HTTP {}", resp.status()));
        }

        let total_bytes = resp.content_length().unwrap_or(0);
        let mut downloaded_bytes: u64 = 0;
        let mut last_pct: usize = 0;

        let mut file = File::create(dest).map_err(|e| e.to_string())?;
        let mut hasher = Sha256::new();
        let mut stream = resp.bytes_stream();
        while let Some(chunk) = stream.next().await {
            let bytes = chunk.map_err(|e| format!("Stream interrumpido descargando Horizon: {e}"))?;
            hasher.update(&bytes);
            file.write_all(&bytes).map_err(|e| e.to_string())?;
            downloaded_bytes = downloaded_bytes.saturating_add(bytes.len() as u64);

            if let Some(sink) = app {
                let pct = if total_bytes > 0 {
                    ((downloaded_bytes as f64 / total_bytes as f64) * 95.0)
                        .round()
                        .clamp(2.0, 95.0) as usize
                } else {
                    40
                };
                if pct != last_pct && (pct >= last_pct + 3 || total_bytes == 0) {
                    last_pct = pct;
                    let mb = downloaded_bytes as f64 / (1024.0 * 1024.0);
                    let detail = if total_bytes > 0 {
                        format!(
                            "{} ({:.1} / {:.1} MB)",
                            label,
                            mb,
                            total_bytes as f64 / (1024.0 * 1024.0)
                        )
                    } else {
                        format!("{} ({:.1} MB)", label, mb)
                    };
                    GameEngine::emit_progress(
                        sink,
                        "Descargando runtime Horizon Rust",
                        pct,
                        100,
                        &detail,
                    );
                }
            }
        }
        file.flush().map_err(|e| e.to_string())?;

        let actual = format!("{:x}", hasher.finalize());
        if !actual.eq_ignore_ascii_case(expected_sha256) {
            let _ = fs::remove_file(dest);
            return Err(format!(
                "SHA-256 inválido en descarga de Horizon (esperado {expected_sha256}, obtenido {actual}). Posible release en curso; reintenta en unos minutos."
            ));
        }
        Ok(())
    }

    fn safe_join_rel(base: &Path, rel: &Path) -> Result<PathBuf, String> {
        let mut out = base.to_path_buf();
        for comp in rel.components() {
            match comp {
                Component::Normal(part) => out.push(part),
                Component::CurDir => {}
                Component::ParentDir | Component::RootDir | Component::Prefix(_) => {
                    return Err(format!("Ruta insegura detectada dentro del archivo: {}", rel.display()));
                }
            }
        }
        Ok(out)
    }

    fn extract_archive_safely(archive_path: &Path, extract_dir: &Path) -> Result<(), String> {
        fs::create_dir_all(extract_dir).map_err(|e| e.to_string())?;
        let name = archive_path
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or("")
            .to_ascii_lowercase();

        let limits = crate::security::ArchiveLimits {
            max_entries: 50_000,
            max_file_bytes: MAX_HORIZON_EXTRACT_BYTES,
            max_total_bytes: MAX_HORIZON_EXTRACT_BYTES,
        };
        if name.ends_with(".tar.gz") || name.ends_with(".tgz") {
            return crate::security::extract_tar_gz_secure(archive_path, extract_dir, &limits)
                .map(|_| ());
        }

        if name.ends_with(".zip") {
            return crate::security::extract_zip_secure(archive_path, extract_dir, &limits)
                .map(|_| ());
        }

        Err(format!("Formato de archivo Horizon no soportado: {name}"))
    }

    fn find_horizon_root_dir(extract_dir: &Path) -> Option<PathBuf> {
        let client_name = Self::binary_name("horizon-client");
        if extract_dir.join(&client_name).is_file() {
            return Some(extract_dir.to_path_buf());
        }
        if let Ok(entries) = fs::read_dir(extract_dir) {
            for entry in entries.flatten() {
                let p = entry.path();
                if p.is_dir() && p.join(&client_name).is_file() {
                    return Some(p);
                }
            }
        }
        None
    }

    fn finalize_permissions(current_dir: &Path) {
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            for name in ["horizon-client", "horizon-prepare", "horizon-ctl", "horizon-server"] {
                let bin = current_dir.join(Self::binary_name(name));
                if bin.is_file() {
                    if let Ok(meta) = fs::metadata(&bin) {
                        let mut perms = meta.permissions();
                        perms.set_mode(0o755);
                        let _ = fs::set_permissions(&bin, perms);
                    }
                }
            }
        }
        #[cfg(target_os = "macos")]
        {
            let _ = Command::new("xattr")
                .args(["-dr", "com.apple.quarantine"])
                .arg(current_dir)
                .status();
        }
    }

    async fn ensure_mojang_resources(
        app: &dyn EventSink,
        root_dir: &Path,
        mc_version: &str,
        expected_client_sha1: &str,
        expected_server_sha1: &str,
    ) -> Result<HorizonMojangPaths, String> {
        let client = Self::http_client()?;

        let manifest = VersionFetcher::fetch_mojang_manifest().await?;
        let ver_entry = manifest
            .versions
            .iter()
            .find(|v| v.id == mc_version)
            .ok_or_else(|| format!("Minecraft '{mc_version}' requerido por Horizon no figura en el manifiesto de Mojang"))?;

        let mc_version = crate::security::validate_single_segment(mc_version)?;
        let ver_dir = root_dir.join("versions").join(mc_version);
        fs::create_dir_all(&ver_dir).map_err(|e| e.to_string())?;
        let ver_json_path = ver_dir.join(format!("{mc_version}.json"));

        let ver_json_text = client
            .get(&ver_entry.url)
            .timeout(std::time::Duration::from_secs(60))
            .send()
            .await
            .map_err(|e| format!("Error descargando {mc_version}.json: {e}"))?
            .text()
            .await
            .map_err(|e| format!("Error leyendo {mc_version}.json: {e}"))?;
        fs::write(&ver_json_path, &ver_json_text).map_err(|e| e.to_string())?;

        let ver_json: Value = serde_json::from_str(&ver_json_text).map_err(|e| e.to_string())?;

        let client_url = ver_json
            .get("downloads")
            .and_then(|d| d.get("client"))
            .and_then(|c| c.get("url"))
            .and_then(|u| u.as_str())
            .ok_or("URL de client.jar ausente en Mojang JSON")?;
        let client_sha = ver_json
            .get("downloads")
            .and_then(|d| d.get("client"))
            .and_then(|c| c.get("sha1"))
            .and_then(|u| u.as_str())
            .unwrap_or(expected_client_sha1);
        let client_jar = ver_dir.join(format!("{mc_version}.jar"));
        GameEngine::download_if_needed(&client, client_url, &client_jar, Some(client_sha)).await?;

        let server_url = ver_json
            .get("downloads")
            .and_then(|d| d.get("server"))
            .and_then(|c| c.get("url"))
            .and_then(|u| u.as_str())
            .ok_or("URL de server.jar ausente en Mojang JSON")?;
        let server_sha = ver_json
            .get("downloads")
            .and_then(|d| d.get("server"))
            .and_then(|c| c.get("sha1"))
            .and_then(|u| u.as_str())
            .unwrap_or(expected_server_sha1);
        let server_jar = ver_dir.join("server.jar");
        GameEngine::download_if_needed(&client, server_url, &server_jar, Some(server_sha)).await?;

        let libraries_dir = root_dir.join("libraries");
        let assets_dir = root_dir.join("assets");
        fs::create_dir_all(&libraries_dir).map_err(|e| e.to_string())?;
        fs::create_dir_all(&assets_dir).map_err(|e| e.to_string())?;

        if let Some(libs) = ver_json.get("libraries").and_then(|v| v.as_array()) {
            let _ = GameEngine::download_libraries(app, &client, libs, &libraries_dir, None).await?;
        }
        let _ = GameEngine::download_vanilla_assets(app, &client, &ver_json, &assets_dir, mc_version)
            .await?;

        Ok(HorizonMojangPaths {
            version_json: ver_json_path,
            client_jar,
            server_jar,
            libraries_dir,
            assets_dir,
        })
    }

    fn run_horizon_prepare(
        app: &dyn EventSink,
        current_dir: &Path,
        prepared_dir: &Path,
        mojang: &HorizonMojangPaths,
        java_bin: &str,
        mc_version: &str,
    ) -> Result<(), String> {
        let prep_bin = current_dir.join(Self::binary_name("horizon-prepare"));
        if !prep_bin.is_file() {
            return Err("Binario horizon-prepare ausente".to_string());
        }

        fs::create_dir_all(prepared_dir).map_err(|e| e.to_string())?;

        let prep_api = Self::query_launch_api(&prep_bin, current_dir);
        let supports = |flag: &str| -> bool {
            prep_api
                .as_ref()
                .map(|api| api.has(flag))
                .unwrap_or_else(|| matches!(flag, "--prepare" | "--server-jar" | "--minecraft-dir"))
        };

        let java_path = Path::new(java_bin);
        let java_bin_dir = java_path.parent();
        let java_home = java_bin_dir.and_then(|p| p.parent());
        let old_path = std::env::var("PATH").unwrap_or_default();
        let sep = if cfg!(windows) { ";" } else { ":" };
        let new_path = match java_bin_dir {
            Some(dir) => format!("{}{}{}", dir.display(), sep, old_path),
            None => old_path,
        };

        let mut cmd = Command::new(&prep_bin);
        cmd.current_dir(current_dir).env("PATH", &new_path);
        if let Some(home) = java_home {
            cmd.env("JAVA_HOME", home);
            if supports("--java-home") {
                cmd.args(["--java-home", &home.to_string_lossy()]);
            }
        }
        cmd.arg("--prepare")
            .args(["--server-jar", &mojang.server_jar.to_string_lossy()]);

        if supports("--version-json") {
            cmd.args(["--version-json", &mojang.version_json.to_string_lossy()]);
        }
        if supports("--client-jar") {
            cmd.args(["--client-jar", &mojang.client_jar.to_string_lossy()]);
        }
        if supports("--libraries-dir") {
            cmd.args(["--libraries-dir", &mojang.libraries_dir.to_string_lossy()]);
        }
        if supports("--assets-dir") {
            cmd.args(["--assets-dir", &mojang.assets_dir.to_string_lossy()]);
        }
        if !supports("--version-json") && supports("--minecraft-dir") {
            if let Ok(root_dir) = LauncherManager::get_root_dir() {
                cmd.args(["--minecraft-dir", &root_dir.to_string_lossy()]);
            }
        }
        if supports("--output") {
            cmd.args(["--output", &prepared_dir.to_string_lossy()]);
        }
        if supports("--complete") {
            cmd.arg("--complete");
        }
        let use_json_progress = supports("--progress");
        if use_json_progress {
            cmd.args(["--progress", "json"]);
        }

        cmd.stdout(Stdio::piped()).stderr(Stdio::piped());

        let mut child = cmd
            .spawn()
            .map_err(|e| format!("No se pudo ejecutar horizon-prepare: {e}"))?;

        let stderr_handle = child.stderr.take().map(|mut err_pipe| {
            std::thread::spawn(move || {
                let mut buf = String::new();
                let _ = std::io::Read::read_to_string(&mut err_pipe, &mut buf);
                buf
            })
        });

        let mut last_error_msg: Option<String> = None;
        if let Some(stdout) = child.stdout.take() {
            let reader = BufReader::new(stdout);
            for line in reader.lines().map_while(Result::ok) {
                let trimmed = line.trim();
                if trimmed.is_empty() {
                    continue;
                }
                if use_json_progress {
                    if let Ok(obj) = serde_json::from_str::<Value>(trimmed) {
                        if let Some(err) = obj.get("error").and_then(|v| v.as_str()) {
                            last_error_msg = Some(err.to_string());
                            GameEngine::emit_log(app, &format!("[Horizon] Error: {err}"), "ERROR");
                        }
                        if let Some(msg) = obj.get("message").and_then(|v| v.as_str()) {
                            GameEngine::emit_log(app, &format!("[Horizon] {msg}"), "INFO");
                        }
                        if let Some(frac) = obj.get("fraction").and_then(|v| v.as_f64()) {
                            let pct = (frac.clamp(0.0, 1.0) * 100.0).round() as usize;
                            GameEngine::emit_progress(
                                app,
                                &format!("Horizon: preparando Minecraft {mc_version}"),
                                pct.max(1),
                                100,
                                "Compilando assets y datos",
                            );
                        }
                        continue;
                    }
                }
                GameEngine::emit_log(app, &format!("[Horizon] {trimmed}"), "INFO");
            }
        }

        let status = child
            .wait()
            .map_err(|e| format!("Error esperando a horizon-prepare: {e}"))?;
        let stderr = stderr_handle
            .and_then(|h| h.join().ok())
            .unwrap_or_default();
        if !status.success() {
            let detail = last_error_msg
                .filter(|s| !s.is_empty())
                .unwrap_or_else(|| stderr.trim().to_string());
            return Err(format!("horizon-prepare falló ({}): {detail}", status));
        }

        // Si el binario no soportaba `--complete`, ejecutar explícitamente `sounds`.
        if !supports("--complete") {
            let mut sounds_cmd = Command::new(&prep_bin);
            sounds_cmd
                .current_dir(current_dir)
                .env("PATH", &new_path)
                .arg("sounds");
            if supports("--assets-dir") {
                sounds_cmd.args(["--assets-dir", &mojang.assets_dir.to_string_lossy()]);
            }
            if supports("--version-json") {
                sounds_cmd.args(["--version-json", &mojang.version_json.to_string_lossy()]);
            }
            if supports("--output") {
                sounds_cmd.args(["--output", &prepared_dir.to_string_lossy()]);
            }
            if let Some(home) = java_home {
                sounds_cmd.env("JAVA_HOME", home);
            }
            if let Ok(sounds_out) = sounds_cmd.output() {
                if !sounds_out.status.success() {
                    GameEngine::emit_log(
                        app,
                        "[Horizon] Nota: algunos sonidos opcionales no pudieron copiarse.",
                        "WARN",
                    );
                }
            }
        }

        GameEngine::emit_log(
            app,
            "[Horizon] Recursos y archivos de juego listos.",
            "INFO",
        );
        Ok(())
    }

    pub(crate) fn extract_horizon_manifest_url(
        detail: &str,
        mc_version: &str,
    ) -> Option<(String, String)> {
        if !detail.contains("version file Horizon knows") {
            return None;
        }
        const PREFIX: &str = "https://piston-meta.mojang.com/v1/packages/";
        let start = detail.find(PREFIX)?;
        let rest = &detail[start..];
        let end = rest
            .find(|c: char| c.is_whitespace() || matches!(c, ',' | ';' | ')' | '"' | '\''))
            .unwrap_or(rest.len());
        let url = &rest[..end];
        let after_prefix = url.strip_prefix(PREFIX)?;
        let (sha1, filename) = after_prefix.split_once('/')?;
        let expected_filename = format!("{mc_version}.json");
        if sha1.len() == 40
            && sha1.chars().all(|c| c.is_ascii_hexdigit())
            && filename == expected_filename
        {
            Some((url.to_string(), sha1.to_ascii_lowercase()))
        } else {
            None
        }
    }

    async fn sync_horizon_manifest_fallback(
        current_dir: &Path,
        mojang_version_json: &Path,
        mc_version: &str,
        url: &str,
        expected_sha1: &str,
    ) -> Result<(), String> {
        let client = Self::http_client()?;

        let bytes = client
            .get(url)
            .timeout(std::time::Duration::from_secs(60))
            .send()
            .await
            .map_err(|e| format!("No se pudo descargar el manifiesto Mojang esperado por Horizon: {e}"))?
            .error_for_status()
            .map_err(|e| format!("Mojang devolvió error para el manifiesto de Horizon: {e}"))?
            .bytes()
            .await
            .map_err(|e| format!("Error leyendo manifiesto Mojang: {e}"))?;

        let actual_sha1 = format!("{:x}", Sha1::digest(&bytes));
        if !actual_sha1.eq_ignore_ascii_case(expected_sha1) {
            return Err(format!(
                "SHA-1 inconsistente para manifiesto {mc_version}.json (esperado {expected_sha1}, recibido {actual_sha1})"
            ));
        }

        let local_manifest = current_dir
            .join(".local")
            .join("minecraft")
            .join(mc_version)
            .join("manifest.json");
        if let Some(parent) = local_manifest.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
        fs::write(&local_manifest, &bytes).map_err(|e| e.to_string())?;
        if let Some(parent) = mojang_version_json.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
        fs::write(mojang_version_json, &bytes).map_err(|e| e.to_string())?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_sha256sums_matches_exact_asset() {
        let sample = "\
e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  horizon-windows-x64.zip
0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  horizon-linux-x86_64.tar.gz
";
        assert_eq!(
            HorizonManager::parse_sha256sums(sample, "horizon-linux-x86_64.tar.gz").as_deref(),
            Some("0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
        );
        assert!(HorizonManager::parse_sha256sums(sample, "nonexistent.tar.gz").is_none());
    }

    #[test]
    fn test_safe_join_rel_blocks_traversal() {
        let base = Path::new("/tmp/horizon-test");
        assert!(HorizonManager::safe_join_rel(base, Path::new("../../etc/passwd")).is_err());
        assert!(HorizonManager::safe_join_rel(base, Path::new("/abs/path")).is_err());
        assert_eq!(
            HorizonManager::safe_join_rel(base, Path::new("horizon/client")).unwrap(),
            PathBuf::from("/tmp/horizon-test/horizon/client")
        );
    }

    #[test]
    fn test_pick_jdk_ignores_jre_and_prefers_exact_major() {
        let jre25 = crate::models::SystemJavaInfo {
            path: "/opt/jre-25/bin/java".to_string(),
            version: "25 (Adoptium)".to_string(),
            major_version: 25,
            is_valid: true,
            has_javac: false,
        };
        let jdk25 = crate::models::SystemJavaInfo {
            path: "/opt/jdk-25/bin/java".to_string(),
            version: "25 (Adoptium)".to_string(),
            major_version: 25,
            is_valid: true,
            has_javac: true,
        };
        let jdk26 = crate::models::SystemJavaInfo {
            path: "/opt/jdk-26/bin/java".to_string(),
            version: "26 (Adoptium)".to_string(),
            major_version: 26,
            is_valid: true,
            has_javac: true,
        };
        let picked = HorizonManager::pick_jdk_from_list(vec![jre25.clone(), jdk26, jdk25], 25);
        assert_eq!(picked.as_deref(), Some("/opt/jdk-25/bin/java"));

        let none_when_only_jre = HorizonManager::pick_jdk_from_list(vec![jre25], 25);
        assert!(none_when_only_jre.is_none());
    }

    #[test]
    fn test_extract_horizon_manifest_url_from_prepare_error() {
        let msg = "horizon-prepare falló (exit status: 1): /home/u/.local/share/GhosttyLauncher/versions/26.3/26.3.json is not a 26.3 version file Horizon knows (sha1 969f7ab0ce024e8dcf95372971bcf291b34ed9f7); your launcher may have rewritten it, or Mojang republished it. Prepare from the Horizon launcher, which downloads Mojang's own, or save https://piston-meta.mojang.com/v1/packages/11f1aefe473eefba0af62e3286c33b692807b2eb/26.3.json as /home/u/.local/share/GhosttyLauncher/horizon/current/.local/minecraft/26.3/manifest.json and prepare again.";
        let parsed = HorizonManager::extract_horizon_manifest_url(msg, "26.3");
        assert_eq!(
            parsed,
            Some((
                "https://piston-meta.mojang.com/v1/packages/11f1aefe473eefba0af62e3286c33b692807b2eb/26.3.json".to_string(),
                "11f1aefe473eefba0af62e3286c33b692807b2eb".to_string(),
            ))
        );
        assert!(HorizonManager::extract_horizon_manifest_url(msg, "26.4").is_none());
        assert!(HorizonManager::extract_horizon_manifest_url("https://evil.example/a/26.3.json is not a 26.3 version file Horizon knows", "26.3").is_none());
    }

    #[test]
    fn test_summarize_release_notes_cleans_markdown() {
        let md = "![banner](https://example.com/a.png)\n\n## Highlights\n- Improved [`chunk`](https://example.com/pr/1) meshing **speed**\n* Fixed Vulkan swapchain resize\n- Third fix\n";
        let sum = HorizonManager::summarize_release_notes(Some(md));
        assert_eq!(sum, "Highlights · Improved chunk meshing speed");
        assert_eq!(HorizonManager::summarize_release_notes(None), "");
    }
}
