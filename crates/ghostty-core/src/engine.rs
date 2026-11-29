use crate::accounts::AccountManager;
use crate::events::{CoreEvent, EventSink, SharedEventSink};
use crate::instances::InstanceManager;
use crate::launcher::LauncherManager;
use crate::models::Instance;
use crate::versions::VersionFetcher;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use sha1::{Digest, Sha1};
use std::collections::HashMap;
use std::fs::{self, File};
use std::io::{BufRead, BufReader};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, LazyLock, Mutex};
use zip::ZipArchive;

pub static RUNNING_GAME: LazyLock<Arc<Mutex<Option<Child>>>> =
    LazyLock::new(|| Arc::new(Mutex::new(None)));
static LAUNCH_IN_FLIGHT: AtomicBool = AtomicBool::new(false);

pub(crate) struct LaunchFlightGuard;
impl Drop for LaunchFlightGuard {
    fn drop(&mut self) {
        LAUNCH_IN_FLIGHT.store(false, Ordering::Release);
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct LaunchProgressEvent {
    pub stage: String,
    pub current: usize,
    pub total: usize,
    pub detail: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GameLogEvent {
    pub line: String,
    pub level: String,
}

#[derive(Deserialize)]
struct AssetIndexFile {
    objects: HashMap<String, AssetObject>,
}

#[derive(Deserialize, Clone)]
struct AssetObject {
    hash: String,
    #[allow(dead_code)]
    size: u64,
}

pub struct GameEngine;

impl GameEngine {
    pub fn emit_progress(
        sink: &dyn EventSink,
        stage: &str,
        current: usize,
        total: usize,
        detail: &str,
    ) {
        sink.emit(CoreEvent::LaunchProgress(LaunchProgressEvent {
            stage: stage.to_string(),
            current,
            total,
            detail: detail.to_string(),
        }));
    }

    pub fn emit_log(sink: &dyn EventSink, line: &str, level: &str) {
        sink.emit(CoreEvent::GameLog(GameLogEvent {
            line: line.to_string(),
            level: level.to_string(),
        }));
    }

    pub(crate) fn verify_sha1(path: &Path, expected_sha1: &str) -> bool {
        if expected_sha1.is_empty() {
            return path.exists();
        }
        if let Ok(bytes) = fs::read(path) {
            let mut hasher = Sha1::new();
            hasher.update(&bytes);
            let hash = format!("{:x}", hasher.finalize());
            return hash.eq_ignore_ascii_case(expected_sha1);
        }
        false
    }

    pub(crate) async fn download_if_needed(
        _client: &reqwest::Client,
        url: &str,
        dest: &Path,
        expected_sha1: Option<&str>,
    ) -> Result<(), String> {
        if dest.exists() {
            if let Some(sha) = expected_sha1 {
                if Self::verify_sha1(dest, sha) {
                    return Ok(());
                }
            } else if let Ok(meta) = fs::metadata(dest) {
                if meta.len() > 0 {
                    return Ok(());
                }
            }
        }

        let policy = crate::security::DownloadPolicy::public_https(512 * 1024 * 1024);
        let expected = expected_sha1
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(|s| crate::security::ExpectedHash::Sha1(s.to_string()));
        crate::security::download_verified_to_file(&policy, url, expected.as_ref(), dest).await?;
        Ok(())
    }

    fn current_os_name() -> &'static str {
        #[cfg(target_os = "windows")]
        {
            "windows"
        }
        #[cfg(target_os = "macos")]
        {
            "osx"
        }
        #[cfg(target_os = "linux")]
        {
            "linux"
        }
    }

    fn is_library_allowed(lib: &Value) -> bool {
        // Evaluador completo: os.name + os.arch + features (antes solo os.name).
        crate::game::rules::allows(lib.get("rules"), &crate::game::rules::Features::new())
    }

    fn maven_to_path(coord: &str) -> Option<(String, String)> {
        let parts: Vec<&str> = coord.split(':').collect();
        if parts.len() < 3 {
            return None;
        }
        let group = parts[0].replace('.', "/");
        let artifact = parts[1];
        let version = parts[2];
        let classifier = if parts.len() >= 4 {
            Some(parts[3])
        } else {
            None
        };

        let filename = if let Some(c) = classifier {
            format!("{}-{}-{}.jar", artifact, version, c)
        } else {
            format!("{}-{}.jar", artifact, version)
        };

        let rel_path = format!("{}/{}/{}/{}", group, artifact, version, filename);
        Some((rel_path, filename))
    }

    fn extract_native_jar(jar_path: &Path, natives_dir: &Path) {
        const MAX_NATIVE_FILE_BYTES: u64 = 64 * 1024 * 1024;
        if let Ok(file) = File::open(jar_path) {
            if let Ok(mut archive) = ZipArchive::new(file) {
                for i in 0..archive.len() {
                    if let Ok(mut entry) = archive.by_index(i) {
                        let name = entry.name().to_string();
                        if name.starts_with("META-INF")
                            || entry.is_dir()
                            || name.contains('\\')
                            || name.contains("..")
                        {
                            continue;
                        }
                        if name.ends_with(".so")
                            || name.ends_with(".dll")
                            || name.ends_with(".dylib")
                        {
                            if let Some(fname) = Path::new(&name)
                                .file_name()
                                .and_then(|s| s.to_str())
                                .and_then(|s| crate::security::validate_single_segment(s).ok())
                            {
                                let out_path = natives_dir.join(fname);
                                if let Ok(mut out_file) = File::create(&out_path) {
                                    let mut limited = std::io::Read::take(&mut entry, MAX_NATIVE_FILE_BYTES + 1);
                                    match std::io::copy(&mut limited, &mut out_file) {
                                        Ok(n) if n <= MAX_NATIVE_FILE_BYTES => {}
                                        _ => {
                                            let _ = fs::remove_file(&out_path);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    pub async fn download_libraries(
        sink: &dyn EventSink,
        client: &reqwest::Client,
        all_libraries: &[Value],
        libraries_dir: &Path,
        natives_dir: Option<&Path>,
    ) -> Result<Vec<PathBuf>, String> {
        let mut classpath_entries: Vec<PathBuf> = Vec::new();
        let total_libs = all_libraries.len();

        for (idx, lib) in all_libraries.iter().enumerate() {
            if !Self::is_library_allowed(lib) {
                continue;
            }

            let lib_name = lib
                .get("name")
                .and_then(|n| n.as_str())
                .unwrap_or("unknown");
            Self::emit_progress(
                sink,
                "Descargando librerías",
                idx + 1,
                total_libs,
                lib_name,
            );

            if let Some(artifact) = lib.get("downloads").and_then(|d| d.get("artifact")) {
                let path_str = artifact.get("path").and_then(|p| p.as_str()).unwrap_or("");
                let url = artifact.get("url").and_then(|u| u.as_str()).unwrap_or("");
                let sha1 = artifact.get("sha1").and_then(|s| s.as_str());

                if !path_str.is_empty() {
                    let dest = crate::security::safe_join(libraries_dir, path_str)?;

                    if !url.is_empty() {
                        Self::download_if_needed(client, url, &dest, sha1).await?;
                    } else if !dest.exists() {
                        Self::emit_log(
                            sink,
                            &format!(
                                "[GhosttyEngine] Falta la librería local {}; reinstala el loader.",
                                dest.display()
                            ),
                            "ERROR",
                        );
                    }

                    if dest.exists() {
                        if let Some(nat_dir) = natives_dir {
                            if lib_name.contains(":natives-") {
                                Self::extract_native_jar(&dest, nat_dir);
                            }
                        }
                        classpath_entries.push(dest);
                    }
                }
            } else if let Some((rel_path, _)) = Self::maven_to_path(lib_name) {
                let base_url = lib
                    .get("url")
                    .and_then(|u| u.as_str())
                    .unwrap_or("https://libraries.minecraft.net/");
                let full_url = format!("{}/{}", base_url.trim_end_matches('/'), rel_path);
                let dest = crate::security::safe_join(libraries_dir, &rel_path)?;
                Self::download_if_needed(client, &full_url, &dest, None).await?;
                classpath_entries.push(dest);
            }

            if let Some(nat_dir) = natives_dir {
                let os_key = format!("natives-{}", Self::current_os_name());
                if let Some(classifier_obj) = lib
                    .get("downloads")
                    .and_then(|d| d.get("classifiers"))
                    .and_then(|c| c.get(&os_key))
                {
                    let path_str = classifier_obj
                        .get("path")
                        .and_then(|p| p.as_str())
                        .unwrap_or("");
                    let url = classifier_obj
                        .get("url")
                        .and_then(|u| u.as_str())
                        .unwrap_or("");
                    let sha1 = classifier_obj.get("sha1").and_then(|s| s.as_str());
                    if !path_str.is_empty() && !url.is_empty() {
                        let dest = crate::security::safe_join(libraries_dir, path_str)?;
                        Self::download_if_needed(client, url, &dest, sha1).await?;
                        Self::extract_native_jar(&dest, nat_dir);
                        classpath_entries.push(dest);
                    }
                }
            }
        }

        Ok(classpath_entries)
    }

    pub async fn download_vanilla_assets(
        sink: &dyn EventSink,
        client: &reqwest::Client,
        vanilla_json: &Value,
        assets_dir: &Path,
        fallback_id: &str,
    ) -> Result<String, String> {
        let mut asset_index_id = fallback_id.to_string();
        if let Some(asset_idx) = vanilla_json.get("assetIndex") {
            asset_index_id = asset_idx
                .get("id")
                .and_then(|i| i.as_str())
                .unwrap_or(fallback_id)
                .to_string();
            let idx_url = asset_idx.get("url").and_then(|u| u.as_str()).unwrap_or("");
            let idx_sha1 = asset_idx.get("sha1").and_then(|s| s.as_str());

            if !idx_url.is_empty() {
                let safe_idx_id = crate::security::validate_single_segment(&asset_index_id)?;
                let idx_dest = assets_dir
                    .join("indexes")
                    .join(format!("{}.json", safe_idx_id));
                Self::download_if_needed(client, idx_url, &idx_dest, idx_sha1).await?;

                if let Ok(idx_content) = fs::read_to_string(&idx_dest) {
                    if let Ok(parsed_idx) = serde_json::from_str::<AssetIndexFile>(&idx_content) {
                        let objects_dir = assets_dir.join("objects");
                        let missing: Vec<(String, AssetObject)> = parsed_idx
                            .objects
                            .into_iter()
                            .filter(|(_, obj)| {
                                if obj.hash.len() < 2
                                    || !obj.hash.is_ascii()
                                    || !obj.hash.bytes().all(|b| b.is_ascii_hexdigit())
                                {
                                    return false;
                                }
                                let prefix = &obj.hash[0..2];
                                !objects_dir.join(prefix).join(&obj.hash).exists()
                            })
                            .collect();

                        if !missing.is_empty() {
                            Self::emit_log(
                                sink,
                                &format!(
                                    "[GhosttyEngine] Descargando {} assets faltantes en paralelo...",
                                    missing.len()
                                ),
                                "INFO",
                            );
                            let total_missing = missing.len();
                            let chunk_size = LauncherManager::load_config()
                                .ok()
                                .map(|c| c.max_concurrent_downloads)
                                .filter(|&n| n >= 2)
                                .unwrap_or(10)
                                .clamp(2, 32) as usize;
                            let mut failed_assets: Vec<String> = Vec::new();
                            for (chunk_idx, chunk) in missing.chunks(chunk_size).enumerate() {
                                let current_done =
                                    std::cmp::min((chunk_idx + 1) * chunk_size, total_missing);
                                Self::emit_progress(
                                    sink,
                                    "Descargando Assets de recursos",
                                    current_done,
                                    total_missing,
                                    &format!("{}/{} objetos", current_done, total_missing),
                                );

                                let mut tasks = Vec::new();
                                for (_name, obj) in chunk {
                                    let prefix = obj.hash[0..2].to_string();
                                    let hash = obj.hash.clone();
                                    let url = format!(
                                        "https://resources.download.minecraft.net/{}/{}",
                                        prefix, hash
                                    );
                                    let dest = objects_dir.join(&prefix).join(&hash);
                                    let c = client.clone();
                                    tasks.push((
                                        hash.clone(),
                                        tokio::spawn(async move {
                                            Self::download_if_needed(&c, &url, &dest, Some(&hash)).await
                                        }),
                                    ));
                                }
                                for (hash, t) in tasks {
                                    match t.await {
                                        Ok(Ok(())) => {}
                                        Ok(Err(e)) => failed_assets.push(format!("{hash}: {e}")),
                                        Err(e) => failed_assets.push(format!("{hash}: tarea interrumpida ({e})")),
                                    }
                                }
                            }
                            if !failed_assets.is_empty() {
                                let sample = failed_assets
                                    .iter()
                                    .take(3)
                                    .cloned()
                                    .collect::<Vec<_>>()
                                    .join("; ");
                                return Err(format!(
                                    "Falló la descarga de {} asset(s) vanilla ({sample})",
                                    failed_assets.len()
                                ));
                            }
                        }
                    }
                }
            }
        }
        Ok(asset_index_id)
    }

    pub async fn launch_game_real(sink: SharedEventSink, instance: Instance) -> Result<String, String> {
        Self::launch_game_with_args(sink, instance, Vec::new()).await
    }

    pub async fn launch_game_with_args(
        sink: SharedEventSink,
        instance: Instance,
        caller_game_args: Vec<String>,
    ) -> Result<String, String> {
        let _flight_guard = Self::acquire_launch_flight()?;
        Self::ensure_no_running_game()?;

        let root_dir = LauncherManager::get_root_dir()?;
        let config = LauncherManager::load_config()?;
        let accounts = AccountManager::load_accounts()?;
        let mut active_account = accounts
            .into_iter()
            .find(|a| a.is_active)
            .ok_or("No hay ninguna cuenta activa seleccionada.")?;

        if active_account.account_type.eq_ignore_ascii_case("Microsoft")
            || active_account.account_type.eq_ignore_ascii_case("ElyBy")
        {
            match AccountManager::ensure_access_token(&active_account.id).await {
                Ok(fresh) if !fresh.is_empty() => {
                    active_account.access_token = Some(fresh);
                }
                Ok(_) => {}
                Err(e) => {
                    Self::emit_log(
                        sink.as_ref(),
                        &format!("[GhosttyEngine] Aviso al refrescar sesión: {e}"),
                        "WARN",
                    );
                }
            }
        }

        let instance_dir = InstanceManager::get_instance_dir(&instance.id)?;
        let versions_dir = root_dir.join("versions");
        let libraries_dir = root_dir.join("libraries");
        let assets_dir = root_dir.join("assets");
        let natives_dir = versions_dir.join(&instance.mc_version).join("natives");
        fs::create_dir_all(&natives_dir).map_err(|e| e.to_string())?;

        let client = crate::shared_http_client()?;

        Self::emit_log(
            sink.as_ref(),
            &format!(
                "[GhosttyEngine] Preparando lanzamiento de '{}' (MC {} - {})",
                instance.name, instance.mc_version, instance.loader
            ),
            "INFO",
        );

        Self::emit_progress(
            sink.as_ref(),
            "Resolviendo versión de Mojang",
            1,
            5,
            &instance.mc_version,
        );
        let manifest = VersionFetcher::fetch_mojang_manifest().await?;
        let ver_entry = manifest
            .versions
            .iter()
            .find(|v| v.id == instance.mc_version)
            .ok_or_else(|| {
                format!(
                    "La versión {} no existe en el manifiesto oficial de Mojang.",
                    instance.mc_version
                )
            })?;

        let vanilla_ver_dir = versions_dir.join(&instance.mc_version);
        fs::create_dir_all(&vanilla_ver_dir).map_err(|e| e.to_string())?;
        let vanilla_json_path =
            vanilla_ver_dir.join(format!("{}.json", instance.mc_version));

        if !vanilla_json_path.exists() && !ver_entry.url.is_empty() {
            Self::download_if_needed(&client, &ver_entry.url, &vanilla_json_path, None).await?;
        }

        // Forge/NeoForge se lanzan desde su propio perfil instalado, que hereda de
        // la versión vanilla mediante inheritsFrom.
        let launch_version_id = match instance.loader.to_ascii_lowercase().as_str() {
            "forge" => format!(
                "{}-forge-{}",
                instance.mc_version,
                instance.loader_version.clone().unwrap_or_default()
            ),
            "neoforge" => format!(
                "neoforge-{}",
                instance.loader_version.clone().unwrap_or_default()
            ),
            _ => instance.mc_version.clone(),
        };

        let vanilla_json = crate::game::version::resolve(&versions_dir, &launch_version_id)
            .map_err(|e| format!("No se pudo resolver la versión {}: {}", launch_version_id, e))?;

        let client_jar_path =
            vanilla_ver_dir.join(format!("{}.jar", instance.mc_version));
        if let Some(dl_client) = vanilla_json.get("downloads").and_then(|d| d.get("client")) {
            let url = dl_client.get("url").and_then(|u| u.as_str()).unwrap_or("");
            let sha1 = dl_client.get("sha1").and_then(|s| s.as_str());
            if !url.is_empty() {
                Self::emit_progress(
                    sink.as_ref(),
                    "Verificando cliente base (.jar)",
                    1,
                    1,
                    &format!("{}.jar", instance.mc_version),
                );
                Self::download_if_needed(&client, url, &client_jar_path, sha1).await?;
            }
        }

        let mut main_class = vanilla_json
            .get("mainClass")
            .and_then(|m| m.as_str())
            .unwrap_or("net.minecraft.client.main.Main")
            .to_string();

        let mut all_libraries: Vec<Value> = vanilla_json
            .get("libraries")
            .and_then(|l| l.as_array())
            .cloned()
            .unwrap_or_default();

        let mut extra_jvm_args: Vec<String> = Vec::new();
        let mut extra_game_args: Vec<String> = caller_game_args;

        if instance.loader.eq_ignore_ascii_case("fabric") {
            Self::emit_log(
                sink.as_ref(),
                "[GhosttyEngine] Resolviendo perfil de Fabric Loader...",
                "INFO",
            );
            let loader_ver = match &instance.loader_version {
                Some(v) if !v.is_empty() => v.clone(),
                _ => {
                    let meta_url = format!(
                        "https://meta.fabricmc.net/v2/versions/loader/{}",
                        instance.mc_version
                    );
                    let resp: Value = client
                        .get(&meta_url)
                        .send()
                        .await
                        .map_err(|e| e.to_string())?
                        .error_for_status()
                        .map_err(|e| format!("Error HTTP consultando versiones de Fabric: {e}"))?
                        .json()
                        .await
                        .map_err(|e| e.to_string())?;
                    resp.as_array()
                        .and_then(|arr| arr.first())
                        .and_then(|first| first.get("loader"))
                        .and_then(|l| l.get("version"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("0.16.10")
                        .to_string()
                }
            };

            let fabric_profile_url = format!(
                "https://meta.fabricmc.net/v2/versions/loader/{}/{}/profile/json",
                instance.mc_version, loader_ver
            );
            let fabric_json: Value = client
                .get(&fabric_profile_url)
                .send()
                .await
                .map_err(|e| format!("Error descargando perfil Fabric: {}", e))?
                .error_for_status()
                .map_err(|e| format!("Error HTTP descargando perfil Fabric: {}", e))?
                .json()
                .await
                .map_err(|e| e.to_string())?;

            if let Some(mc) = fabric_json.get("mainClass").and_then(|m| m.as_str()) {
                main_class = mc.to_string();
            }
            if let Some(libs) = fabric_json.get("libraries").and_then(|l| l.as_array()) {
                for l in libs {
                    all_libraries.push(l.clone());
                }
            }
            if let Some(args) = fabric_json.get("arguments") {
                if let Some(jvm) = args.get("jvm").and_then(|j| j.as_array()) {
                    for a in jvm {
                        if let Some(s) = a.as_str() {
                            extra_jvm_args.push(s.to_string());
                        }
                    }
                }
                if let Some(game) = args.get("game").and_then(|g| g.as_array()) {
                    for a in game {
                        if let Some(s) = a.as_str() {
                            extra_game_args.push(s.to_string());
                        }
                    }
                }
            }
        } else if instance.loader.eq_ignore_ascii_case("quilt") {
            Self::emit_log(
                sink.as_ref(),
                "[GhosttyEngine] Resolviendo perfil de Quilt Loader...",
                "INFO",
            );
            let loader_ver = match &instance.loader_version {
                Some(v) if !v.is_empty() => v.clone(),
                _ => {
                    let meta_url = format!(
                        "https://meta.quiltmc.org/v3/versions/loader/{}",
                        instance.mc_version
                    );
                    let resp: Value = client
                        .get(&meta_url)
                        .send()
                        .await
                        .map_err(|e| e.to_string())?
                        .error_for_status()
                        .map_err(|e| format!("Error HTTP consultando versiones de Quilt: {e}"))?
                        .json()
                        .await
                        .map_err(|e| e.to_string())?;
                    resp.as_array()
                        .and_then(|arr| arr.first())
                        .and_then(|first| first.get("loader"))
                        .and_then(|l| l.get("version"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("0.27.1")
                        .to_string()
                }
            };

            let quilt_profile_url = format!(
                "https://meta.quiltmc.org/v3/versions/loader/{}/{}/profile/json",
                instance.mc_version, loader_ver
            );
            let quilt_json: Value = client
                .get(&quilt_profile_url)
                .send()
                .await
                .map_err(|e| format!("Error descargando perfil Quilt: {}", e))?
                .error_for_status()
                .map_err(|e| format!("Error HTTP descargando perfil Quilt: {}", e))?
                .json()
                .await
                .map_err(|e| e.to_string())?;

            if let Some(mc) = quilt_json.get("mainClass").and_then(|m| m.as_str()) {
                main_class = mc.to_string();
            }
            if let Some(libs) = quilt_json.get("libraries").and_then(|l| l.as_array()) {
                for l in libs {
                    all_libraries.push(l.clone());
                }
            }
            if let Some(args) = quilt_json.get("arguments") {
                if let Some(jvm) = args.get("jvm").and_then(|j| j.as_array()) {
                    for a in jvm {
                        if let Some(s) = a.as_str() {
                            extra_jvm_args.push(s.to_string());
                        }
                    }
                }
                if let Some(game) = args.get("game").and_then(|g| g.as_array()) {
                    for a in game {
                        if let Some(s) = a.as_str() {
                            extra_game_args.push(s.to_string());
                        }
                    }
                }
            }
        }

        let mut classpath_entries = Self::download_libraries(
            sink.as_ref(),
            &client,
            &all_libraries,
            &libraries_dir,
            Some(&natives_dir),
        )
        .await?;
        classpath_entries.push(client_jar_path.clone());

        let asset_index_id = Self::download_vanilla_assets(
            sink.as_ref(),
            &client,
            &vanilla_json,
            &assets_dir,
            &instance.mc_version,
        )
        .await?;

        if let Some(ref pre_hook) = instance.pre_launch_hook {
            if !pre_hook.trim().is_empty() {
                Self::emit_log(
                    sink.as_ref(),
                    &format!("[GhosttyEngine] Ejecutando Pre-Launch Hook: {}", pre_hook),
                    "INFO",
                );
                #[cfg(target_os = "windows")]
                let _ = Command::new("cmd")
                    .args(["/C", pre_hook])
                    .current_dir(&instance_dir)
                    .status();
                #[cfg(not(target_os = "windows"))]
                let _ = Command::new("sh")
                    .args(["-c", pre_hook])
                    .current_dir(&instance_dir)
                    .status();
            }
        }

        let cp_sep = if cfg!(target_os = "windows") { ";" } else { ":" };
        let classpath_str = classpath_entries
            .iter()
            .map(|p| p.to_string_lossy().to_string())
            .collect::<Vec<_>>()
            .join(cp_sep);

        let min_ram = instance.min_ram_mb.unwrap_or(config.min_ram_mb);
        let max_ram = instance.max_ram_mb.unwrap_or(config.max_ram_mb);
        let configured_java = if !instance.java_path.trim().is_empty() {
            instance.java_path.clone()
        } else {
            config.java_path.clone()
        };

        let needed_java = vanilla_json
            .get("javaVersion")
            .and_then(|j| j.get("majorVersion"))
            .and_then(Value::as_u64)
            .map(|v| v as u32)
            .unwrap_or_else(|| crate::java::required_major(&instance.mc_version));

        // "java" del PATH no sirve: el sistema puede tener 25 y Forge 1.21 necesita 21.
        let java_bin = if configured_java.trim().is_empty() || configured_java == "java" {
            match crate::java::pick_for_major(needed_java) {
                Some(bin) => bin,
                None => {
                    Self::emit_log(
                        sink.as_ref(),
                        &format!(
                            "[GhosttyEngine] Java {}+ no encontrado en el sistema. Descargando automáticamente OpenJDK {} de Adoptium...",
                            needed_java, needed_java
                        ),
                        "INFO",
                    );
                    match crate::java::adoptium::install(needed_java).await {
                        Ok(installed) => {
                            Self::emit_log(
                                sink.as_ref(),
                                &format!("[GhosttyEngine] OpenJDK {} instalado exitosamente en {}.", needed_java, installed.path),
                                "INFO",
                            );
                            installed.path
                        }
                        Err(e) => {
                            Self::emit_log(
                                sink.as_ref(),
                                &format!("[GhosttyEngine] Error descargando Java {}: {}", needed_java, e),
                                "WARN",
                            );
                            crate::java::pick_for(&instance.mc_version).unwrap_or(configured_java)
                        }
                    }
                }
            }
        } else {
            configured_java
        };

        let actual_major = crate::java::JavaDetector::probe(Path::new(&java_bin))
            .map(|i| i.major_version)
            .unwrap_or(needed_java);

        Self::emit_log(
            sink.as_ref(),
            &format!(
                "[GhosttyEngine] Java: {} (Mayor: {}, MC {} requiere {}+)",
                java_bin, actual_major, instance.mc_version, needed_java
            ),
            "INFO",
        );

        let access_token = active_account
            .access_token
            .clone()
            .unwrap_or_else(|| "0".to_string());
        let user_type = match active_account.account_type.as_str() {
            "Microsoft" => "msa",
            "ElyBy" => "mojang",
            _ => "legacy",
        };

        // Contexto para las plantillas `${...}` del JSON de versión.
        let mut ctx = crate::game::args::ArgContext::new();
        ctx.insert("auth_player_name".into(), active_account.username.clone());
        ctx.insert("version_name".into(), launch_version_id.clone());
        ctx.insert("game_directory".into(), instance_dir.to_string_lossy().to_string());
        ctx.insert("assets_root".into(), assets_dir.to_string_lossy().to_string());
        ctx.insert("assets_index_name".into(), asset_index_id.clone());
        ctx.insert("auth_uuid".into(), active_account.uuid.replace('-', ""));
        ctx.insert("auth_access_token".into(), access_token.clone());
        ctx.insert("user_type".into(), user_type.to_string());
        ctx.insert("version_type".into(), "GhosttyLauncher".to_string());
        ctx.insert("classpath".into(), classpath_str.clone());
        ctx.insert("natives_directory".into(), natives_dir.to_string_lossy().to_string());
        ctx.insert("launcher_name".into(), "GhosttyLauncher".to_string());
        ctx.insert("launcher_version".into(), "0.1.0".to_string());
        ctx.insert("library_directory".into(), libraries_dir.to_string_lossy().to_string());
        ctx.insert("classpath_separator".into(), cp_sep.to_string());
        ctx.insert("user_properties".into(), "{}".to_string());
        // MC acepta vacíos; si faltaran, quedarían flags como --clientId sin valor.
        ctx.insert("clientid".into(), String::new());
        ctx.insert("auth_xuid".into(), String::new());

        // Sin features activas: resolución y quickPlay se añaden a mano más abajo,
        // así el JSON no las duplica.
        let features = crate::game::rules::Features::new();
        let arguments_json = vanilla_json.get("arguments");

        let mut jvm_args: Vec<String> = vec![format!("-Xms{}M", min_ram), format!("-Xmx{}M", max_ram)];

        let json_jvm = crate::game::args::build(arguments_json, "jvm", &ctx, &features);
        let uses_json_jvm = !json_jvm.is_empty();
        if uses_json_jvm {
            jvm_args.extend(json_jvm);
        } else {
            jvm_args.push("-Dminecraft.launcher.brand=GhosttyLauncher".to_string());
            jvm_args.push("-Dminecraft.launcher.version=0.1.0".to_string());
        }

        // Garantizar que la ruta a los nativos de LWJGL y Java esté siempre presente
        let natives_str = natives_dir.to_string_lossy().to_string();
        if !jvm_args.iter().any(|a| a.starts_with("-Djava.library.path=")) {
            jvm_args.push(format!("-Djava.library.path={natives_str}"));
        }
        if !jvm_args.iter().any(|a| a.starts_with("-Dorg.lwjgl.librarypath=")) {
            jvm_args.push(format!("-Dorg.lwjgl.librarypath={natives_str}"));
        }
        if !jvm_args.iter().any(|a| a.starts_with("-Dorg.lwjgl.system.SharedLibraryExtractPath=")) {
            jvm_args.push(format!("-Dorg.lwjgl.system.SharedLibraryExtractPath={natives_str}"));
        }

        if active_account.account_type == "ElyBy" {
            jvm_args.push("-Dminecraft.api.env=custom".to_string());
            jvm_args.push("-Dminecraft.api.auth.host=https://authserver.ely.by".to_string());
            jvm_args.push("-Dminecraft.api.account.host=https://account.ely.by".to_string());
            jvm_args.push("-Dminecraft.api.services.host=https://account.ely.by".to_string());
            jvm_args.push("-Dminecraft.api.session.host=https://sessionserver.ely.by".to_string());
        }

        let custom_args_str = if !instance.custom_jvm_args.trim().is_empty() {
            &instance.custom_jvm_args
        } else {
            &config.custom_jvm_args
        };
        for arg in custom_args_str.split_whitespace() {
            jvm_args.push(arg.to_string());
        }
        for arg in extra_jvm_args {
            jvm_args.push(arg);
        }

        // Si el runtime seleccionado es anterior a Java 24, descartar opciones no reconocidas
        if actual_major < 24 {
            jvm_args.retain(|arg| !arg.contains("--sun-misc-unsafe-memory-access"));
        }

        // Parchear -DignoreList para ModLauncher en Forge/NeoForge
        // Evita que 1.20.1.jar se cargue como módulo duplicado (_1._20._1) causando ResolutionException
        patch_forge_ignore_list(&mut jvm_args, &client_jar_path, &instance.mc_version);

        if !uses_json_jvm {
            jvm_args.push("-cp".to_string());
            jvm_args.push(classpath_str);
        }
        jvm_args.push(main_class.clone());

        let mut game_args = crate::game::args::build(arguments_json, "game", &ctx, &features);
        if game_args.is_empty() {
            if let Some(legacy) = vanilla_json.get("minecraftArguments").and_then(Value::as_str) {
                game_args = crate::game::args::build_legacy(legacy, &ctx);
            }
        }
        if game_args.is_empty() {
            // Último recurso: lo mínimo que acepta el cliente.
            game_args = vec![
                "--username".to_string(),
                active_account.username.clone(),
                "--version".to_string(),
                instance.mc_version.clone(),
                "--gameDir".to_string(),
                instance_dir.to_string_lossy().to_string(),
                "--assetsDir".to_string(),
                assets_dir.to_string_lossy().to_string(),
                "--assetIndex".to_string(),
                asset_index_id.clone(),
                "--uuid".to_string(),
                active_account.uuid.replace('-', ""),
                "--accessToken".to_string(),
                access_token.clone(),
                "--userType".to_string(),
                user_type.to_string(),
                "--versionType".to_string(),
                "GhosttyLauncher".to_string(),
            ];
        }

        if let Some(ref res) = instance.resolution {
            if let Some(s) = res.as_str() {
                let trimmed = s.trim().to_lowercase();
                if trimmed == "fullscreen" {
                    game_args.push("--fullscreen".to_string());
                } else if let Some((w, h)) = trimmed.split_once('x') {
                    if !w.is_empty() && !h.is_empty() {
                        game_args.push("--width".to_string());
                        game_args.push(w.to_string());
                        game_args.push("--height".to_string());
                        game_args.push(h.to_string());
                    }
                }
            } else if let Some(obj) = res.as_object() {
                if obj.get("fullscreen").and_then(|f| f.as_bool()).unwrap_or(false) {
                    game_args.push("--fullscreen".to_string());
                } else if let (Some(w), Some(h)) = (
                    obj.get("width").and_then(|v| v.as_u64()),
                    obj.get("height").and_then(|v| v.as_u64()),
                ) {
                    game_args.push("--width".to_string());
                    game_args.push(w.to_string());
                    game_args.push("--height".to_string());
                    game_args.push(h.to_string());
                }
            }
        }

        if let Some(ref srv) = instance.server_auto_connect {
            if let Some(s) = srv.as_str() {
                let trimmed = s.trim();
                if !trimmed.is_empty() {
                    game_args.push("--quickPlayMultiplayer".to_string());
                    game_args.push(trimmed.to_string());
                }
            } else if let Some(obj) = srv.as_object() {
                if let Some(host) = obj.get("host").and_then(|h| h.as_str()) {
                    let trimmed = host.trim();
                    if !trimmed.is_empty() {
                        let port = obj.get("port").and_then(|p| p.as_u64()).unwrap_or(25565);
                        game_args.push("--quickPlayMultiplayer".to_string());
                        game_args.push(format!("{}:{}", trimmed, port));
                    }
                }
            }
        }

        for g in extra_game_args {
            game_args.push(g);
        }

        Self::emit_log(
            sink.as_ref(),
            &format!(
                "[GhosttyEngine] classpath: {} entradas; jar cliente {} ({})",
                classpath_entries.len(),
                if client_jar_path.exists() { "presente" } else { "FALTA" },
                client_jar_path.display()
            ),
            if client_jar_path.exists() { "INFO" } else { "ERROR" },
        );

        Self::emit_progress(
            sink.as_ref(),
            "Iniciando Máquina Virtual Java",
            5,
            5,
            &format!("{} ({}MB RAM)", java_bin, max_ram),
        );
        Self::emit_log(
            sink.as_ref(),
            &format!(
                "[GhosttyEngine] Ejecutando: {} -Xms{}M -Xmx{}M ... {}",
                java_bin, min_ram, max_ram, main_class
            ),
            "INFO",
        );

        let mut cmd = if let Some(ref wrapper) = instance.wrapper_command {
            if !wrapper.trim().is_empty() {
                let mut parts = wrapper.split_whitespace();
                let prog = parts.next().unwrap_or(&java_bin);
                let mut c = Command::new(prog);
                for p in parts {
                    c.arg(p);
                }
                c.arg(&java_bin);
                c
            } else {
                Command::new(&java_bin)
            }
        } else {
            Command::new(&java_bin)
        };

        let _instance_lock = crate::security::acquire_instance_lock(&instance.id).await;

        let safe_env = crate::security::filter_safe_launch_env(&instance.env_vars);
        if instance.creator_mode {
            let _ = crate::presets::apply_creator_mode_options(&instance_dir);
        }
        cmd.args(&jvm_args)
            .args(&game_args)
            .envs(safe_env)
            .current_dir(&instance_dir)
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());

        let child = cmd.spawn().map_err(|e| {
            format!(
                "No se pudo iniciar Java ('{}'). Verifica que tengas Java 17/21 instalado. Error: {}",
                java_bin, e
            )
        })?;

        Self::attach_and_track_child(sink, &instance, instance_dir, child)
    }

    pub(crate) fn acquire_launch_flight() -> Result<LaunchFlightGuard, String> {
        if LAUNCH_IN_FLIGHT
            .compare_exchange(false, true, Ordering::AcqRel, Ordering::Acquire)
            .is_err()
        {
            return Err("Ya hay un lanzamiento en preparación.".to_string());
        }
        Ok(LaunchFlightGuard)
    }

    pub fn ensure_no_running_game() -> Result<(), String> {
        let mut guard = RUNNING_GAME.lock().map_err(|e| e.to_string())?;
        if let Some(ref mut child) = *guard {
            if let Ok(None) = child.try_wait() {
                return Err("Ya hay una instancia de Minecraft en ejecución.".to_string());
            }
            // Limpia entrada previa ya finalizada para no retener Child zombie
            *guard = None;
        }
        Ok(())
    }

    pub fn attach_and_track_child(
        sink: SharedEventSink,
        instance: &Instance,
        instance_dir: PathBuf,
        mut child: Child,
    ) -> Result<String, String> {
        let pid = child.id();
        crate::discord::DiscordRpcManager::set_playing_instance(
            &instance.name,
            &instance.mc_version,
            &instance.loader,
        );
        Self::emit_log(
            sink.as_ref(),
            &format!(
                "[GhosttyEngine] Proceso iniciado ({}) con PID: {}",
                instance.loader, pid
            ),
            "INFO",
        );

        let stdout_handle = child.stdout.take().map(|stdout| {
            let sink_clone = sink.clone();
            std::thread::spawn(move || {
                let reader = BufReader::new(stdout);
                for line in reader.lines().flatten() {
                    let level = if line.contains("WARN") {
                        "WARN"
                    } else if line.contains("ERROR") || line.contains("Exception") || line.contains("PANIC") {
                        "ERROR"
                    } else {
                        "INFO"
                    };
                    Self::emit_log(sink_clone.as_ref(), &line, level);
                }
            })
        });

        let stderr_handle = child.stderr.take().map(|stderr| {
            let sink_clone = sink.clone();
            std::thread::spawn(move || {
                let reader = BufReader::new(stderr);
                for line in reader.lines().flatten() {
                    Self::emit_log(sink_clone.as_ref(), &line, "ERROR");
                }
            })
        });

        {
            let mut guard = RUNNING_GAME.lock().map_err(|e| e.to_string())?;
            *guard = Some(child);
        }

        sink.emit(CoreEvent::GameStarted {
            instance_id: instance.id.clone(),
        });

        // Espera a ambos lectores de stdout/stderr antes de cosechar el hijo y emitir GameExited (evita logs tardíos y zombies).
        let post_exit = instance.post_exit_command.clone();
        let inst_dir_for_exit = instance_dir;
        let sink_exit = sink;
        std::thread::spawn(move || {
            if let Some(h) = stdout_handle {
                let _ = h.join();
            }
            if let Some(h) = stderr_handle {
                let _ = h.join();
            }
            if let Ok(mut guard) = RUNNING_GAME.lock() {
                if let Some(mut tracked) = guard.take() {
                    if tracked.id() == pid {
                        // Suelta el mutex antes de esperar si el proceso aún estuviera cerrándose tras cerrar pipes
                        drop(guard);
                        let _ = tracked.wait();
                    } else {
                        *guard = Some(tracked);
                    }
                }
            }
            crate::discord::DiscordRpcManager::restore_idle();
            sink_exit.emit(CoreEvent::GameExited);
            if let Some(ref exit_cmd) = post_exit {
                if !exit_cmd.trim().is_empty() {
                    #[cfg(target_os = "windows")]
                    let _ = Command::new("cmd")
                        .args(["/C", exit_cmd])
                        .current_dir(&inst_dir_for_exit)
                        .status();
                    #[cfg(not(target_os = "windows"))]
                    let _ = Command::new("sh")
                        .args(["-c", exit_cmd])
                        .current_dir(&inst_dir_for_exit)
                        .status();
                }
            }
        });

        let mut instances = LauncherManager::load_instances()?;
        if let Some(inst) = instances.iter_mut().find(|i| i.id == instance.id) {
            inst.last_played = Some(chrono::Utc::now().to_rfc3339());
            inst.play_time_minutes += 1;
        }
        let _ = LauncherManager::save_instances(&instances);

        Ok(format!(
            "Minecraft {} ({}) en ejecución [PID {}]",
            instance.name, instance.mc_version, pid
        ))
    }

    pub fn kill_running_game() -> Result<String, String> {
        let mut guard = RUNNING_GAME.lock().map_err(|e| e.to_string())?;
        if let Some(mut child) = guard.take() {
            drop(guard);
            let _ = child.kill();
            let _ = child.wait();
            crate::discord::DiscordRpcManager::restore_idle();
            return Ok("Proceso de Minecraft detenido.".to_string());
        }
        Err("No hay ningún juego en ejecución.".to_string())
    }
}

/// Parchea `-DignoreList` en los argumentos JVM cuando ModLauncher/Forge está en uso.
/// ModLauncher excluye del layer de módulos bootstrap todo archivo cuyo nombre comience
/// con alguna entrada de ignoreList. Al incluir el nombre real del client jar (p. ej. `1.20.1.jar`)
/// y `${mc_version}.jar`, evitamos que JPMS cree un módulo automático duplicado (`_1._20._1`)
/// que colisione con el paquete `net.minecraft.data` del módulo `minecraft`.
fn patch_forge_ignore_list(jvm_args: &mut Vec<String>, client_jar_path: &Path, mc_version: &str) {
    let client_name = client_jar_path
        .file_name()
        .map(|f| f.to_string_lossy().to_string())
        .unwrap_or_default();
    let mc_name = format!("{}.jar", mc_version);

    let mut ignore_entries: Vec<String> = Vec::new();
    let mut has_ignore_arg = false;

    for arg in jvm_args.iter() {
        if let Some(rest) = arg.strip_prefix("-DignoreList=") {
            has_ignore_arg = true;
            for item in rest.split(',') {
                let trimmed = item.trim();
                if !trimmed.is_empty() && !ignore_entries.contains(&trimmed.to_string()) {
                    ignore_entries.push(trimmed.to_string());
                }
            }
        }
    }

    if !has_ignore_arg {
        return;
    }

    if !client_name.is_empty() && !ignore_entries.contains(&client_name) {
        ignore_entries.push(client_name);
    }
    if !mc_name.is_empty() && !ignore_entries.contains(&mc_name) {
        ignore_entries.push(mc_name);
    }
    if !ignore_entries.contains(&"client.jar".to_string()) {
        ignore_entries.push("client.jar".to_string());
    }

    let merged_value = format!("-DignoreList={}", ignore_entries.join(","));
    jvm_args.retain(|arg| !arg.starts_with("-DignoreList="));
    jvm_args.push(merged_value);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_patch_forge_ignore_list_appends_and_unifies() {
        let mut args = vec![
            "-Xmx4G".to_string(),
            "-DignoreList=bootstraplauncher,fmlcore,forge-,${version_name}.jar".to_string(),
        ];
        let client_path = PathBuf::from("/home/user/.local/share/versions/1.20.1/1.20.1.jar");
        patch_forge_ignore_list(&mut args, &client_path, "1.20.1");

        let ignore_arg = args.iter().find(|a| a.starts_with("-DignoreList=")).unwrap();
        assert!(ignore_arg.contains("1.20.1.jar"));
        assert!(ignore_arg.contains("client.jar"));
        assert!(ignore_arg.contains("fmlcore"));
        assert_eq!(args.iter().filter(|a| a.starts_with("-DignoreList=")).count(), 1);
    }

    #[test]
    fn test_patch_forge_ignore_list_noop_when_not_forge() {
        let mut args = vec!["-Xmx4G".to_string(), "-cp".to_string(), "libs.jar".to_string()];
        let client_path = PathBuf::from("/path/to/1.20.1.jar");
        patch_forge_ignore_list(&mut args, &client_path, "1.20.1");
        assert_eq!(args.len(), 3);
        assert!(!args.iter().any(|a| a.starts_with("-DignoreList=")));
    }

    #[test]
    fn test_acquire_launch_flight_prevents_concurrent_launches() {
        let guard = GameEngine::acquire_launch_flight().expect("primer acquire debe funcionar");
        assert!(GameEngine::acquire_launch_flight().is_err());
        drop(guard);
        assert!(GameEngine::acquire_launch_flight().is_ok());
    }
}
