pub mod commands;
pub use ghostty_core::{
    accounts, capes, diagnostics, discord, engine, events, export, forge, game, horizon,
    instances, java, launcher, models, modpack, modrinth, versions,
};

use commands::*;
use ghostty_core::events::{CoreEvent, EventSink, SharedEventSink};
use tauri::{AppHandle, Emitter};

/// Adaptador de eventos que puentea `ghostty_core::events::EventSink` hacia `tauri::AppHandle`.
pub struct TauriEventSink(AppHandle);

impl TauriEventSink {
    pub fn shared(app: &AppHandle) -> SharedEventSink {
        std::sync::Arc::new(Self(app.clone()))
    }
}

impl EventSink for TauriEventSink {
    fn emit(&self, event: CoreEvent) {
        let name = event.name();
        match event {
            CoreEvent::LaunchProgress(payload) => {
                let _ = self.0.emit(name, payload);
            }
            CoreEvent::GameLog(payload) => {
                let _ = self.0.emit(name, payload);
            }
            CoreEvent::GameExited => {
                let _ = self.0.emit(name, ());
            }
            CoreEvent::ModpackProgress(payload) => {
                let _ = self.0.emit(name, payload);
            }
        }
    }
}

const RENDER_MODE_PREFIX: &str = "v2:";
static RENDER_MODE_SEQ: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

fn parse_valid_render_mode(mode: &str) -> Option<&'static str> {
    match mode {
        "zero_vram" => Some("zero_vram"),
        "dmabuf_balanced" => Some("dmabuf_balanced"),
        "gpu_full" => Some("gpu_full"),
        _ => None,
    }
}

pub fn read_linux_render_mode() -> String {
    #[cfg(target_os = "linux")]
    if let Some(raw) = std::env::var_os("GHOSTTY_COMPOSITOR") {
        let env_mode = raw.to_string_lossy().trim().to_lowercase();
        match env_mode.as_str() {
            "zero_vram" | "shm" => return "zero_vram".to_string(),
            "balanced" | "dmabuf_balanced" => return "dmabuf_balanced".to_string(),
            _ => {}
        }
    }
    // Por defecto WebKitGTK corre sin restricciones en GPU completo; GHOSTTY_COMPOSITOR permite fallback por entorno si hace falta
    "gpu_full".to_string()
}

pub fn save_linux_render_mode(mode: &str) -> Result<String, String> {
    let valid = parse_valid_render_mode(mode)
        .ok_or_else(|| format!("Modo de renderizado inválido: {mode}"))?;
    let root = launcher::LauncherManager::get_root_dir()?;
    std::fs::create_dir_all(&root).map_err(|e| e.to_string())?;
    let target = root.join("compositor.mode");
    let seq = RENDER_MODE_SEQ.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let tmp = root.join(format!("compositor.mode.{}.{}.tmp", std::process::id(), seq));
    std::fs::write(&tmp, format!("{RENDER_MODE_PREFIX}{valid}")).map_err(|e| e.to_string())?;
    if let Err(e) = std::fs::rename(&tmp, &target) {
        let _ = std::fs::remove_file(&tmp);
        return Err(e.to_string());
    }
    Ok(valid.to_string())
}

/// Configura las variables de entorno GTK/WebKitGTK antes de inicializar la ventana.
pub fn configure_linux_render_env() {
    #[cfg(target_os = "linux")]
    {
        if std::env::var_os("MALLOC_TRIM_THRESHOLD_").is_none() {
            std::env::set_var("MALLOC_TRIM_THRESHOLD_", "65536");
        }
        if std::env::var_os("MALLOC_MMAP_THRESHOLD_").is_none() {
            std::env::set_var("MALLOC_MMAP_THRESHOLD_", "65536");
        }

        // Limpia variables heredadas (por app.restart() o sesiones previas) antes de aplicar el modo activo
        if std::env::var_os("GHOSTTY_KEEP_WEBKIT_ENV").is_none() {
            std::env::remove_var("WEBKIT_SKIA_ENABLE_CPU_RENDERING");
            std::env::remove_var("WEBKIT_DISABLE_DMABUF_RENDERER");
            std::env::remove_var("WEBKIT_DISABLE_DMABUF_ATLAS");
            std::env::remove_var("WEBKIT_DMABUF_RENDERER_FORCE_SHM");
            std::env::remove_var("WEBKIT_USE_SKIA_FOR_COMPOSITION");
            std::env::remove_var("WEBKIT_SKIA_CPU_PAINTING_THREADS");
            std::env::remove_var("WEBKIT_SKIA_GPU_PAINTING_THREADS");
            std::env::remove_var("MALLOC_ARENA_MAX");

            match read_linux_render_mode().as_str() {
                "dmabuf_balanced" => {
                    std::env::set_var("WEBKIT_SKIA_ENABLE_CPU_RENDERING", "1");
                    std::env::set_var("WEBKIT_SKIA_CPU_PAINTING_THREADS", "2");
                    std::env::set_var("MALLOC_ARENA_MAX", "2");
                }
                "zero_vram" => {
                    std::env::set_var("WEBKIT_SKIA_ENABLE_CPU_RENDERING", "1");
                    std::env::set_var("WEBKIT_SKIA_CPU_PAINTING_THREADS", "2");
                    std::env::set_var("WEBKIT_DISABLE_DMABUF_RENDERER", "1");
                    std::env::set_var("MALLOC_ARENA_MAX", "2");
                }
                _ => {
                    // gpu_full: deja raster, composición DMA-BUF e hilos GPU nativos de WebKitGTK al máximo sin recortes
                }
            }
        }
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    configure_linux_render_env();

    #[cfg(target_os = "linux")]
    {
        const BUILD_TAG: &str = "0.1.2";

        let mut ghostty = String::new();
        if let Some(raw) = std::env::var_os("GHOSTTY_COMPOSITOR") {
            ghostty = raw.to_string_lossy().trim().to_string().to_lowercase();
        }

        let user_override = std::env::var_os("WEBKIT_USE_SKIA_FOR_COMPOSITION").is_some()
            || std::env::var_os("WEBKIT_DMABUF_RENDERER_FORCE_SHM").is_some();

        let mode;
        if user_override {
            mode = "override del usuario";
        } else if ghostty == "shm" {
            if std::env::var_os("WEBKIT_DMABUF_RENDERER_FORCE_SHM").is_none() {
                std::env::set_var("WEBKIT_DMABUF_RENDERER_FORCE_SHM", "1");
            }
            mode = "shm";
        } else if ghostty == "texturemapper" {
            if std::env::var_os("WEBKIT_USE_SKIA_FOR_COMPOSITION").is_none() {
                std::env::set_var("WEBKIT_USE_SKIA_FOR_COMPOSITION", "0");
            }
            mode = "texturemapper";
        } else {
            mode = match read_linux_render_mode().as_str() {
                "gpu_full" => "gpu-full (240Hz)",
                "dmabuf_balanced" => "dmabuf-balanced (240Hz / ~50MB VRAM)",
                _ => "skia-shm (zero-vram)",
            };
        }

        let cpu_raster = std::env::var_os("WEBKIT_SKIA_ENABLE_CPU_RENDERING").is_some();
        let dmabuf_atlas = std::env::var_os("WEBKIT_DISABLE_DMABUF_ATLAS").is_none()
            && std::env::var_os("WEBKIT_DISABLE_DMABUF_RENDERER").is_none();
        eprintln!(
            "[ghostty] build {} | webkit: {} | raster: {} | atlas: {} | cache: document-viewer",
            BUILD_TAG,
            mode,
            if cpu_raster { "cpu" } else { "gpu" },
            if dmabuf_atlas { "on" } else { "off" }
        );
    }

    // Pool Tokio acotado (2 workers + max 4 blocking, stack reducido) en lugar de 16+ hilos idle.
    let tokio_rt = tokio::runtime::Builder::new_multi_thread()
        .worker_threads(2)
        .max_blocking_threads(4)
        .thread_stack_size(512 * 1024)
        .thread_name("ghostty-tokio")
        .enable_all()
        .build()
        .expect("Failed to create slim Tokio runtime");
    tauri::async_runtime::set(tokio_rt.handle().clone());

    #[cfg(target_os = "linux")]
    tokio_rt.spawn(async {
        extern "C" {
            fn malloc_trim(pad: usize) -> i32;
        }
        let mut interval = tokio::time::interval(std::time::Duration::from_secs(30));
        interval.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Delay);
        interval.tick().await;
        loop {
            interval.tick().await;
            unsafe {
                malloc_trim(0);
            }
        }
    });

    tauri::Builder::default()
        .setup(|app| {
            let _ = launcher::LauncherManager::ensure_structure();
            discord::DiscordRpcManager::init_from_config();

            #[cfg(target_os = "linux")]
            {
                use tauri::Manager;
                use webkit2gtk::{CacheModel, SettingsExt, WebContextExt, WebViewExt};

                for (label, webview_window) in app.webview_windows() {
                    if let Err(err) = webview_window.with_webview(|platform_webview| {
                        let wv = platform_webview.inner();
                        if let Some(ctx) = wv.context() {
                            // DocumentViewer desactiva la caché de páginas de navegación y acota la caché de objetos en WebKitNetworkProcess/WebKitWebProcess
                            ctx.set_cache_model(CacheModel::DocumentViewer);
                        }
                        if let Some(settings) = WebViewExt::settings(&wv) {
                            settings.set_enable_page_cache(false);
                            settings.set_enable_webaudio(false);
                            settings.set_enable_offline_web_application_cache(false);
                        }
                    }) {
                        eprintln!("[ghostty] webview '{label}' settings skipped: {err}");
                    }
                }
            }

            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            get_instances,
            create_instance,
            delete_instance,
            duplicate_instance,
            get_mod_icons,
            update_instance,
            get_instance_mods,
            toggle_instance_mod,
            delete_instance_mod,
            import_local_content,
            get_config,
            save_config,
            update_discord_rpc,
            set_discord_selection,
            get_mojang_versions,
            detect_java,
            download_java_runtime,
            get_java_releases,
            get_accounts,
            add_offline_account,
            iniciar_oauth_dispositivo,
            esperar_autorizacion_microsoft,
            refresh_account_session,
            login_elyby,
            login_elyby_account,
            login_microsoft_account,
            set_active_account,
            get_account_skin,
            get_account_capes,
            set_account_cape,
            update_account_skin,
            remove_account,
            open_launcher_folder,
            open_instance_folder,
            get_instance_logs,
            open_external_url,
            launch_instance,
            stop_instance,
            search_modrinth,
            get_modrinth_versions,
            install_modrinth_mod,
            check_content_updates,
            update_content_item,
            get_pinned_content,
            toggle_content_pin,
            fetch_horizon_status,
            prepare_horizon_runtime,
            analyze_instance_crash,
            audit_instance_mods,
            get_linux_render_mode,
            set_linux_render_mode,
            import_mrpack,
            begin_modpack_upload,
            append_modpack_chunk,
            finish_modpack_upload,
            import_mrpack_bytes,
            install_online_modpack,
            export_instance
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
