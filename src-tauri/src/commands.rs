use crate::accounts::{AccountManager, DeviceCodeResponse};
use crate::capes::Cape;
use crate::diagnostics::{CrashAnalysisResult, ModAuditResult};
use crate::discord::DiscordRpcManager;
use crate::engine::GameEngine;
use crate::horizon::{HorizonManager, HorizonStatus};
use crate::instances::{ensure_supported_loader, InstanceManager};
use crate::java::JavaDetector;
use crate::launcher::LauncherManager;
use crate::models::{Account, Instance, LauncherConfig, ModFileInfo, MojangManifest, SystemJavaInfo};
use crate::modpack::ModpackEngine;
use crate::modrinth::{
    ContentUpdateApplyResult, ContentUpdateCheckResult, ModrinthClient, ModrinthSearchResponse,
    ModrinthVersion,
};
use crate::versions::VersionFetcher;
use std::path::Path;
use std::process::Command;
use tauri::AppHandle;

#[tauri::command]
pub fn get_instances() -> Result<Vec<Instance>, String> {
    LauncherManager::load_instances()
}

#[tauri::command]
pub async fn create_instance(
    name: String,
    mc_version: String,
    loader: String,
    loader_version: Option<String>,
    icon: Option<String>,
    memory_min_mb: Option<u64>,
    memory_max_mb: Option<u64>,
    jvm_args: Option<String>,
    pre_launch_command: Option<String>,
) -> Result<Instance, String> {
    let mut loader_version = loader_version;
    let loader_lower = loader.to_ascii_lowercase();

    if loader_lower == "forge" || loader_lower == "neoforge" {
        let id = crate::forge::ForgeInstaller::install(
            &mc_version,
            &loader_lower,
            loader_version.as_deref(),
        )
        .await?;

        loader_version = Some(if loader_lower == "forge" {
            id.trim_start_matches(&format!("{mc_version}-forge-")).to_string()
        } else {
            id.trim_start_matches("neoforge-").to_string()
        });
    }

    InstanceManager::create_instance(
        name,
        mc_version,
        loader,
        loader_version,
        icon,
        memory_min_mb,
        memory_max_mb,
        jvm_args,
        pre_launch_command,
    )
}

#[tauri::command]
pub fn delete_instance(id: String) -> Result<Vec<Instance>, String> {
    InstanceManager::delete_instance(&id)
}

#[tauri::command]
pub fn update_instance(instance: Instance) -> Result<Vec<Instance>, String> {
    InstanceManager::update_instance(instance)
}

#[tauri::command]
pub fn get_instance_mods(
    instance_id: String,
    kind: Option<String>,
) -> Result<Vec<ModFileInfo>, String> {
    InstanceManager::list_content(&instance_id, kind.as_deref().unwrap_or("mods"))
}

#[tauri::command]
pub fn toggle_instance_mod(
    instance_id: String,
    filename: String,
    kind: Option<String>,
) -> Result<ModFileInfo, String> {
    InstanceManager::toggle_content(&instance_id, &filename, kind.as_deref().unwrap_or("mods"))
}

#[tauri::command]
pub fn delete_instance_mod(
    instance_id: String,
    filename: String,
    kind: Option<String>,
) -> Result<(), String> {
    InstanceManager::delete_content(&instance_id, &filename, kind.as_deref().unwrap_or("mods"))
}

#[tauri::command]
pub async fn import_local_content(
    instance_id: String,
    paths: Vec<String>,
) -> Result<Vec<crate::models::ImportedContentItem>, String> {
    InstanceManager::import_local_content(&instance_id, &paths)
}

#[tauri::command]
pub fn get_config() -> Result<LauncherConfig, String> {
    LauncherManager::load_config()
}

#[tauri::command]
pub fn save_config(config: LauncherConfig) -> Result<(), String> {
    DiscordRpcManager::update_presence(
        config.enable_discord_rpc,
        &config.discord_Rpc_details,
        &config.discord_Rpc_state,
    );
    LauncherManager::save_config(&config)
}

#[tauri::command]
pub fn update_discord_rpc(enabled: bool, details: String, state: String) -> Result<(), String> {
    if let Ok(mut cfg) = LauncherManager::load_config() {
        cfg.enable_discord_rpc = enabled;
        cfg.discord_Rpc_details = details.clone();
        cfg.discord_Rpc_state = state.clone();
        let _ = LauncherManager::save_config(&cfg);
    }
    DiscordRpcManager::update_presence(enabled, &details, &state);
    Ok(())
}

#[tauri::command]
pub async fn get_java_releases() -> Result<Vec<u32>, String> {
    crate::java::adoptium::available_releases().await
}

#[tauri::command]
pub async fn download_java_runtime(
    vendor: String,
    major_version: u32,
) -> Result<SystemJavaInfo, String> {
    match vendor.to_ascii_lowercase().as_str() {
        "temurin" | "adoptium" | "eclipse" => crate::java::adoptium::install(major_version).await,
        "zulu" | "azul" => crate::java::zulu::install(major_version).await,
        "mojang" => Err("Los runtimes de Mojang se distribuyen dinámicamente al lanzar Minecraft. Para instalación manual independiente, por favor usa Adoptium (Temurin) o Azul Zulu.".to_string()),
        "semeru" | "ibm" => Err("El proveedor IBM Semeru requiere licencia especial de compilación. Por favor usa Adoptium (Temurin) o Azul Zulu.".to_string()),
        other => Err(format!(
            "Proveedor '{other}' no soportado todavía; usa Adoptium (Temurin) o Azul Zulu."
        )),
    }
}

#[tauri::command]
pub async fn detect_java() -> Result<Vec<SystemJavaInfo>, String> {
    // Escanear y sondear JVMs lanza procesos: fuera del hilo de la UI.
    tokio::task::spawn_blocking(JavaDetector::detect)
        .await
        .map_err(|e| e.to_string())
}

#[tauri::command]
pub async fn get_mojang_versions() -> Result<MojangManifest, String> {
    VersionFetcher::fetch_mojang_manifest().await
}

#[tauri::command]
pub fn get_accounts() -> Result<Vec<Account>, String> {
    AccountManager::load_accounts()
}

#[tauri::command]
pub fn add_offline_account(username: String) -> Result<Vec<Account>, String> {
    AccountManager::add_account(&username)
}

#[tauri::command]
pub async fn iniciar_oauth_dispositivo() -> Result<DeviceCodeResponse, String> {
    AccountManager::iniciar_oauth_dispositivo().await
}

#[tauri::command]
pub async fn esperar_autorizacion_microsoft(
    device_code: String,
    interval: u64,
) -> Result<Account, String> {
    AccountManager::esperar_autorizacion_microsoft(&device_code, interval).await
}

#[tauri::command]
pub async fn refresh_account_session(account_id: String) -> Result<Vec<Account>, String> {
    AccountManager::refresh_account_session(&account_id).await
}

#[tauri::command]
pub async fn login_elyby(
    correo: String,
    contrasena: String,
    totp: Option<String>,
) -> Result<Vec<Account>, String> {
    AccountManager::login_elyby(&correo, &contrasena, totp).await
}

#[tauri::command]
pub async fn login_elyby_account(
    username: String,
    password: String,
    totp: Option<String>,
) -> Result<Vec<Account>, String> {
    AccountManager::login_elyby(&username, &password, totp).await
}

#[tauri::command]
pub async fn login_microsoft_account(identifier: String) -> Result<Vec<Account>, String> {
    AccountManager::login_microsoft(&identifier).await
}

#[tauri::command]
pub async fn get_account_skin(account_id: String) -> Result<Option<String>, String> {
    crate::capes::skin_url(&account_id).await
}

#[tauri::command]
pub async fn get_account_capes(account_id: String) -> Result<Vec<Cape>, String> {
    crate::capes::list(&account_id).await
}

#[tauri::command]
pub async fn set_account_cape(
    account_id: String,
    cape_id: Option<String>,
) -> Result<Vec<Cape>, String> {
    crate::capes::set(&account_id, cape_id).await
}

#[tauri::command]
pub fn set_active_account(id: String) -> Result<Vec<Account>, String> {
    AccountManager::set_active_account(&id)
}

#[tauri::command]
pub fn update_account_skin(
    id: String,
    skin_url: Option<String>,
    skin_model: Option<String>,
) -> Result<Vec<Account>, String> {
    AccountManager::update_skin(&id, skin_url, skin_model)
}

#[tauri::command]
pub fn remove_account(id: String) -> Result<Vec<Account>, String> {
    AccountManager::remove_account(&id)
}

#[tauri::command]
pub fn open_launcher_folder() -> Result<(), String> {
    let dir = LauncherManager::get_root_dir()?;
    #[cfg(target_os = "windows")]
    {
        let _ = Command::new("explorer").arg(dir).spawn();
    }
    #[cfg(target_os = "macos")]
    {
        let _ = Command::new("open").arg(dir).spawn();
    }
    #[cfg(target_os = "linux")]
    {
        let _ = Command::new("xdg-open").arg(dir).spawn();
    }
    Ok(())
}

#[tauri::command]
pub fn open_instance_folder(instance_id: String) -> Result<(), String> {
    let dir = InstanceManager::get_instance_dir(&instance_id)?;
    #[cfg(target_os = "windows")]
    {
        let _ = Command::new("explorer").arg(dir).spawn();
    }
    #[cfg(target_os = "macos")]
    {
        let _ = Command::new("open").arg(dir).spawn();
    }
    #[cfg(target_os = "linux")]
    {
        let _ = Command::new("xdg-open").arg(dir).spawn();
    }
    Ok(())
}

#[tauri::command]
pub async fn get_instance_logs(instance_id: String) -> Result<Vec<String>, String> {
    tokio::task::spawn_blocking(move || {
        let dir = InstanceManager::get_instance_dir(&instance_id)?;
        let log_path = dir.join("logs").join("latest.log");
        if !log_path.exists() {
            return Ok(vec![
                "[INFO] No se ha generado 'logs/latest.log' para esta estancia todavía.".to_string(),
            ]);
        }

        let file = std::fs::File::open(&log_path)
            .map_err(|e| format!("No se pudo abrir el archivo de logs: {}", e))?;
        let meta = file.metadata().map_err(|e| e.to_string())?;
        let file_len = meta.len();

        use std::io::{BufRead, BufReader, Seek, SeekFrom};
        let mut reader = BufReader::new(file);

        const MAX_TAIL_BYTES: u64 = 2 * 1024 * 1024;
        if file_len > MAX_TAIL_BYTES {
            let _ = reader.seek(SeekFrom::Start(file_len - MAX_TAIL_BYTES));
            let mut dummy = String::new();
            let _ = reader.read_line(&mut dummy);
        }

        let mut lines = Vec::new();
        for line in reader.lines() {
            if let Ok(l) = line {
                lines.push(l);
            }
        }

        if lines.len() > 5000 {
            lines = lines.split_off(lines.len() - 5000);
        }

        if lines.is_empty() {
            lines.push("[INFO] El archivo 'latest.log' está vacío.".to_string());
        }

        Ok(lines)
    })
    .await
    .map_err(|e| format!("Error en tarea de lectura de logs: {}", e))?
}

#[tauri::command]
pub fn open_external_url(url: String) -> Result<(), String> {
    if !url.starts_with("https://") && !url.starts_with("http://") {
        return Err("URL no permitida".to_string());
    }
    if url.contains('\n') || url.contains('\r') || url.contains('\0') {
        return Err("URL inválida".to_string());
    }
    #[cfg(target_os = "windows")]
    {
        let _ = Command::new("rundll32")
            .args(["url.dll,FileProtocolHandler", &url])
            .spawn();
    }
    #[cfg(target_os = "macos")]
    {
        let _ = Command::new("open").arg(&url).spawn();
    }
    #[cfg(target_os = "linux")]
    {
        let _ = Command::new("xdg-open").arg(&url).spawn();
    }
    Ok(())
}

#[tauri::command]
pub async fn launch_instance(app: AppHandle, instance_id: String) -> Result<String, String> {
    let instances = LauncherManager::load_instances()?;
    let target = instances
        .into_iter()
        .find(|i| i.id == instance_id)
        .ok_or("La instancia seleccionada no existe")?;

    ensure_supported_loader(&target.loader)?;

    let sink = crate::TauriEventSink::shared(&app);
    let loader = target.loader.to_ascii_lowercase();
    if loader == "horizon" {
        return HorizonManager::launch_instance(sink, target).await;
    }

    if loader == "forge" || loader == "neoforge" {
        let version = target.loader_version.clone().unwrap_or_default();
        let id = if loader == "forge" {
            format!("{}-forge-{}", target.mc_version, version)
        } else {
            format!("neoforge-{}", version)
        };
        let profile = LauncherManager::get_root_dir()?
            .join("versions")
            .join(&id)
            .join(format!("{id}.json"));
        if !profile.exists() {
            return Err(format!(
                "El perfil de {} no está instalado ({}). Crea la instancia desde Nueva Instancia para instalarlo.",
                target.loader, profile.display()
            ));
        }
    }

    GameEngine::launch_game_real(sink, target).await
}

#[tauri::command]
pub fn stop_instance() -> Result<String, String> {
    GameEngine::kill_running_game()
}

#[tauri::command]
pub async fn search_modrinth(
    query: String,
    loader: Option<String>,
    mc_version: Option<String>,
    project_type: Option<String>,
    limit: Option<u32>,
    offset: Option<u32>,
    index: Option<String>,
) -> Result<ModrinthSearchResponse, String> {
    ModrinthClient::search_mods(
        &query,
        loader.as_deref(),
        mc_version.as_deref(),
        project_type.as_deref(),
        limit.unwrap_or(20),
        offset.unwrap_or(0),
        index.as_deref(),
    )
    .await
}

#[tauri::command]
pub async fn get_modrinth_versions(
    project_id: String,
    loader: Option<String>,
    mc_version: Option<String>,
) -> Result<Vec<ModrinthVersion>, String> {
    ModrinthClient::get_project_versions(&project_id, loader.as_deref(), mc_version.as_deref())
        .await
}

#[tauri::command]
pub async fn install_modrinth_mod(
    instance_id: String,
    download_url: String,
    filename: String,
    version_id: Option<String>,
) -> Result<ModFileInfo, String> {
    ModrinthClient::install_mod_file(
        &instance_id,
        &download_url,
        &filename,
        version_id.as_deref(),
    )
    .await
}

#[tauri::command]
pub async fn check_content_updates(
    instance_id: String,
    kind: String,
) -> Result<ContentUpdateCheckResult, String> {
    ModrinthClient::check_content_updates(&instance_id, &kind).await
}

#[tauri::command]
pub async fn update_content_item(
    instance_id: String,
    kind: String,
    current_filename: String,
    target_version_id: String,
) -> Result<ContentUpdateApplyResult, String> {
    ModrinthClient::update_content_item(&instance_id, &kind, &current_filename, &target_version_id)
        .await
}

#[tauri::command]
pub async fn import_mrpack(
    app: AppHandle,
    path: String,
    custom_name: Option<String>,
) -> Result<Instance, String> {
    let sink = crate::TauriEventSink::shared(&app);
    ModpackEngine::import_mrpack(sink.as_ref(), Path::new(&path), custom_name, None).await
}

#[tauri::command]
pub fn begin_modpack_upload(file_name: String) -> Result<String, String> {
    ModpackEngine::begin_upload(&file_name)
}

#[tauri::command]
pub fn append_modpack_chunk(temp_path: String, chunk_b64: String) -> Result<(), String> {
    ModpackEngine::append_upload_chunk(&temp_path, &chunk_b64)
}

#[tauri::command]
pub async fn finish_modpack_upload(
    app: AppHandle,
    temp_path: String,
    custom_name: Option<String>,
) -> Result<Instance, String> {
    let sink = crate::TauriEventSink::shared(&app);
    ModpackEngine::finish_upload(sink.as_ref(), &temp_path, custom_name).await
}

#[tauri::command]
pub async fn import_mrpack_bytes(
    app: AppHandle,
    bytes: Vec<u8>,
    file_name: String,
    custom_name: Option<String>,
) -> Result<Instance, String> {
    let sink = crate::TauriEventSink::shared(&app);
    ModpackEngine::import_mrpack_bytes(sink.as_ref(), &bytes, &file_name, custom_name, None).await
}

#[tauri::command]
pub async fn install_online_modpack(
    app: AppHandle,
    download_url: String,
    name: String,
    icon_url: Option<String>,
) -> Result<Instance, String> {
    let sink = crate::TauriEventSink::shared(&app);
    ModpackEngine::install_online_modpack(sink.as_ref(), &download_url, Some(name), icon_url).await
}

#[tauri::command]
pub async fn export_instance(instance_id: String, format: String) -> Result<String, String> {
    crate::export::export(&instance_id, &format).await
}

#[tauri::command]
pub fn get_mod_icons(
    instance_id: String,
    filenames: Vec<String>,
    kind: Option<String>,
) -> Result<Vec<(String, Option<String>)>, String> {
    Ok(InstanceManager::mod_icons(
        &instance_id,
        &filenames,
        kind.as_deref().unwrap_or("mods"),
    ))
}

#[tauri::command]
pub fn duplicate_instance(id: String) -> Result<Instance, String> {
    InstanceManager::duplicate_instance(&id)
}

#[tauri::command]
pub fn set_discord_selection(
    instance_name: String,
    mc_version: String,
    loader: String,
) -> Result<(), String> {
    crate::discord::DiscordRpcManager::set_selected_instance(
        &instance_name,
        &mc_version,
        &loader,
    );
    Ok(())
}

#[tauri::command]
pub fn get_pinned_content(instance_id: String, kind: Option<String>) -> Result<Vec<String>, String> {
    ModrinthClient::get_pinned_content(&instance_id, kind.as_deref().unwrap_or("mods"))
}

#[tauri::command]
pub fn toggle_content_pin(
    instance_id: String,
    filename: String,
    kind: Option<String>,
) -> Result<Vec<String>, String> {
    ModrinthClient::toggle_content_pin(&instance_id, kind.as_deref().unwrap_or("mods"), &filename)
}

#[tauri::command]
pub async fn fetch_horizon_status() -> Result<HorizonStatus, String> {
    Ok(HorizonManager::fetch_status().await)
}

#[tauri::command]
pub async fn prepare_horizon_runtime(
    app: AppHandle,
    allow_java_install: Option<bool>,
    force_update: Option<bool>,
) -> Result<HorizonStatus, String> {
    let sink = crate::TauriEventSink::shared(&app);
    HorizonManager::prepare_runtime(
        sink.as_ref(),
        allow_java_install.unwrap_or(false),
        force_update.unwrap_or(false),
    )
    .await
}

#[tauri::command]
pub async fn analyze_instance_crash(instance_id: String) -> Result<CrashAnalysisResult, String> {
    tokio::task::spawn_blocking(move || crate::diagnostics::analyze_instance_crash(&instance_id))
        .await
        .map_err(|e| format!("Error ejecutando diagnóstico: {e}"))?
}

#[tauri::command]
pub async fn audit_instance_mods(instance_id: String) -> Result<ModAuditResult, String> {
    tokio::task::spawn_blocking(move || crate::diagnostics::audit_instance_mods(&instance_id))
        .await
        .map_err(|e| format!("Error ejecutando auditoría de mods: {e}"))?
}

#[tauri::command]
pub fn get_linux_render_mode() -> String {
    crate::read_linux_render_mode()
}

#[tauri::command]
pub fn set_linux_render_mode(
    app: AppHandle,
    mode: String,
    relaunch: Option<bool>,
) -> Result<String, String> {
    let saved = crate::save_linux_render_mode(&mode)?;
    if relaunch.unwrap_or(false) {
        #[cfg(target_os = "linux")]
        {
            if let Some(appimage_path) = std::env::var_os("APPIMAGE") {
                let p = std::path::PathBuf::from(&appimage_path);
                if p.exists() {
                    let mut cmd = std::process::Command::new(&p);
                    cmd.env_remove("WEBKIT_SKIA_ENABLE_CPU_RENDERING")
                        .env_remove("WEBKIT_DISABLE_DMABUF_RENDERER")
                        .env_remove("WEBKIT_DISABLE_DMABUF_ATLAS")
                        .env_remove("WEBKIT_DMABUF_RENDERER_FORCE_SHM")
                        .env_remove("WEBKIT_USE_SKIA_FOR_COMPOSITION")
                        .env_remove("WEBKIT_SKIA_CPU_PAINTING_THREADS")
                        .env_remove("WEBKIT_SKIA_GPU_PAINTING_THREADS")
                        .env_remove("MALLOC_ARENA_MAX");
                    if cmd.spawn().is_ok() {
                        app.exit(0);
                        return Ok(saved);
                    }
                }
            }
        }
        app.restart();
    }
    Ok(saved)
}
