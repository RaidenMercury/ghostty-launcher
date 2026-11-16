use cxx_qt::CxxQtType;
use cxx_qt_lib::QString;
use ghostty_core::accounts::AccountManager;
use ghostty_core::discord::DiscordRpcManager;
use ghostty_core::engine::GameEngine;
use ghostty_core::events::{CoreEvent, EventSink, SharedEventSink};
use ghostty_core::horizon::HorizonManager;
use ghostty_core::instances::InstanceManager;
use ghostty_core::java::JavaDetector;
use ghostty_core::launcher::LauncherManager;
use ghostty_core::models::Account;
use ghostty_core::modpack::ModpackEngine;
use ghostty_core::modrinth::ModrinthClient;
use ghostty_core::versions::VersionFetcher;
use serde::{Deserialize, Serialize};
use std::fs;
use std::path::PathBuf;
use std::pin::Pin;
use std::process::Command;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, OnceLock};

fn shared_runtime() -> &'static tokio::runtime::Runtime {
    static RT: OnceLock<tokio::runtime::Runtime> = OnceLock::new();
    RT.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(4)
            .enable_all()
            .build()
            .expect("Failed to initialize shared Tokio runtime")
    })
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
#[allow(non_snake_case)]
pub struct ThemeSettingsPayload {
    pub preset: String,
    pub accentColor: String,
    pub uiFont: String,
    pub customFontFamily: String,
    pub backdropMode: String,
    pub motionMode: String,
    pub ambientArtworkEnabled: bool,
    pub particlesEnabled: bool,
    pub particlesIdleEnabled: bool,
    pub particlePack: String,
    pub particleDensity: String,
    pub launchBurstEnabled: bool,
    pub uiScale: f64,
    pub language: String,
}

impl Default for ThemeSettingsPayload {
    fn default() -> Self {
        Self {
            preset: "obsidian".to_string(),
            accentColor: "#10b981".to_string(),
            uiFont: "minecraft".to_string(),
            customFontFamily: String::new(),
            backdropMode: "tagged".to_string(),
            motionMode: "full".to_string(),
            ambientArtworkEnabled: true,
            particlesEnabled: true,
            particlesIdleEnabled: true,
            particlePack: "cherry".to_string(),
            particleDensity: "normal".to_string(),
            launchBurstEnabled: true,
            uiScale: 1.0,
            language: "es".to_string(),
        }
    }
}

#[allow(dead_code)]
pub enum AsyncUiUpdate {
    AccountsUpdated(Vec<Account>),
    AccountSkinAndCapes {
        account_id: String,
        skin_data_url: Option<String>,
        capes_json: String,
    },
    DeviceCodeReady(String),
    DeviceCodeCleared,
    AccountBusy(bool),
    InstancesChanged {
        select_id: Option<String>,
    },
    ModsLoaded {
        mods_json: String,
        pinned_json: String,
    },
    ModsLoading(bool),
    ModUpdatesLoaded(String),
    CheckingUpdates(bool),
    ModAuditLoaded(String),
    AuditingMods(bool),
    DiscoverHits {
        hits_json: String,
        total_hits: i32,
    },
    SearchingDiscover(bool),
    DiscoverVersions(String),
    LoadingVersions(bool),
    MojangVersions(String),
    HorizonStatus(String),
    PreparingHorizon(bool),
    JavaRuntimes(String),
    ScanningJava(bool),
    JavaReleases(String),
    DownloadingJava(bool),
    InstanceLogs(Vec<String>),
    CrashAnalysis(String),
    AnalyzingCrash(bool),
    Toast {
        kind: String,
        title: String,
        message: String,
    },
    Burst(String),
}

struct QtEventQueue {
    core_events: Mutex<Vec<CoreEvent>>,
    ui_updates: Mutex<Vec<AsyncUiUpdate>>,
    oauth_cancelled: AtomicBool,
}

impl QtEventQueue {
    fn new() -> Self {
        Self {
            core_events: Mutex::new(Vec::new()),
            ui_updates: Mutex::new(Vec::new()),
            oauth_cancelled: AtomicBool::new(false),
        }
    }

    fn push_ui(&self, update: AsyncUiUpdate) {
        let mut guard = self.ui_updates.lock().unwrap_or_else(|e| e.into_inner());
        if guard.len() > 512 {
            guard.drain(0..128);
        }
        guard.push(update);
    }

    fn drain_core(&self) -> Vec<CoreEvent> {
        let mut guard = self.core_events.lock().unwrap_or_else(|e| e.into_inner());
        std::mem::take(&mut *guard)
    }

    fn drain_ui(&self) -> Vec<AsyncUiUpdate> {
        let mut guard = self.ui_updates.lock().unwrap_or_else(|e| e.into_inner());
        std::mem::take(&mut *guard)
    }
}

impl EventSink for QtEventQueue {
    fn emit(&self, event: CoreEvent) {
        let mut guard = self.core_events.lock().unwrap_or_else(|e| e.into_inner());
        if guard.len() > 1024 {
            guard.drain(0..256);
        }
        guard.push(event);
    }
}

fn encode_base64(bytes: &[u8]) -> String {
    const TABLE: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity((bytes.len() + 2) / 3 * 4);
    for chunk in bytes.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(TABLE[((triple >> 18) & 0x3F) as usize] as char);
        out.push(TABLE[((triple >> 12) & 0x3F) as usize] as char);
        out.push(if chunk.len() > 1 {
            TABLE[((triple >> 6) & 0x3F) as usize] as char
        } else {
            '='
        });
        out.push(if chunk.len() > 2 {
            TABLE[(triple & 0x3F) as usize] as char
        } else {
            '='
        });
    }
    out
}

fn clean_file_url(raw: &str) -> PathBuf {
    let trimmed = raw.trim();
    if let Some(stripped) = trimmed.strip_prefix("file://") {
        PathBuf::from(stripped)
    } else {
        PathBuf::from(trimmed)
    }
}

/// Spawns `xdg-open` (falling back to `gio open`) outside the AppImage library env
/// and reaps the child in a short background thread so no `<defunct>` zombies accumulate.
fn spawn_host_open(target: &str) {
    let target_owned = target.to_string();
    std::thread::spawn(move || {
        #[cfg(target_os = "windows")]
        let attempt = Command::new("cmd").args(["/C", "start", "", &target_owned]).spawn();
        #[cfg(target_os = "macos")]
        let attempt = Command::new("open").arg(&target_owned).spawn();
        #[cfg(all(unix, not(target_os = "macos")))]
        let attempt = {
            let mut cmd = Command::new("xdg-open");
            cmd.arg(&target_owned)
                .env_remove("LD_LIBRARY_PATH")
                .env_remove("QT_PLUGIN_PATH")
                .env_remove("QML2_IMPORT_PATH")
                .env_remove("QML_IMPORT_PATH")
                .env_remove("QT_QPA_PLATFORM")
                .env_remove("QT_QPA_PLATFORMTHEME");
            match cmd.spawn() {
                Ok(c) => Ok(c),
                Err(_) => {
                    let mut gio = Command::new("gio");
                    gio.args(["open", &target_owned])
                        .env_remove("LD_LIBRARY_PATH")
                        .env_remove("QT_PLUGIN_PATH");
                    gio.spawn()
                }
            }
        };
        if let Ok(mut child) = attempt {
            let _ = child.wait();
        }
    });
}

fn theme_settings_path() -> Result<PathBuf, String> {
    Ok(LauncherManager::get_root_dir()?.join("theme_settings.json"))
}

fn load_theme_settings() -> ThemeSettingsPayload {
    if let Ok(path) = theme_settings_path() {
        if let Ok(text) = fs::read_to_string(path) {
            if let Ok(parsed) = serde_json::from_str::<ThemeSettingsPayload>(&text) {
                return parsed;
            }
        }
    }
    ThemeSettingsPayload::default()
}

fn save_theme_settings(payload: &ThemeSettingsPayload) {
    if let Ok(path) = theme_settings_path() {
        if let Ok(json) = serde_json::to_string_pretty(payload) {
            let tmp = path.with_extension("json.tmp");
            if fs::write(&tmp, json).is_ok() {
                let _ = fs::rename(&tmp, &path);
            }
        }
    }
}

#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(QString, active_tab)]
        #[qproperty(QString, active_account_id)]
        #[qproperty(QString, active_account_name)]
        #[qproperty(QString, active_account_type)]
        #[qproperty(QString, active_account_uuid)]
        #[qproperty(QString, active_account_skin)]
        #[qproperty(QString, active_account_model)]
        #[qproperty(QString, accounts_json)]
        #[qproperty(QString, capes_json)]
        #[qproperty(QString, device_code_json)]
        #[qproperty(bool, is_busy_account)]
        #[qproperty(bool, is_launching)]
        #[qproperty(QString, playing_instance_id)]
        #[qproperty(QString, launch_status)]
        #[qproperty(i32, launch_progress)]
        #[qproperty(QString, last_log_line)]
        #[qproperty(QString, logs_json)]
        #[qproperty(QString, crash_analysis_json)]
        #[qproperty(bool, is_analyzing_crash)]
        #[qproperty(QString, mods_json)]
        #[qproperty(QString, pinned_mods_json)]
        #[qproperty(QString, mod_updates_json)]
        #[qproperty(QString, mod_audit_json)]
        #[qproperty(bool, is_loading_mods)]
        #[qproperty(bool, is_checking_updates)]
        #[qproperty(bool, is_auditing_mods)]
        #[qproperty(QString, discover_hits_json)]
        #[qproperty(i32, discover_total_hits)]
        #[qproperty(QString, discover_versions_json)]
        #[qproperty(bool, is_searching_discover)]
        #[qproperty(bool, is_loading_versions)]
        #[qproperty(QString, mojang_versions_json)]
        #[qproperty(QString, horizon_status_json)]
        #[qproperty(bool, is_preparing_horizon)]
        #[qproperty(QString, java_runtimes_json)]
        #[qproperty(QString, java_releases_json)]
        #[qproperty(bool, is_scanning_java)]
        #[qproperty(bool, is_downloading_java)]
        #[qproperty(QString, config_json)]
        #[qproperty(QString, theme_settings_json)]
        #[qproperty(i32, instances_revision)]
        #[qproperty(QString, last_created_instance_id)]
        #[qproperty(i32, toast_seq)]
        #[qproperty(QString, toast_type)]
        #[qproperty(QString, toast_title)]
        #[qproperty(QString, toast_message)]
        #[qproperty(i32, burst_seq)]
        #[qproperty(QString, burst_kind)]
        type LauncherController = super::LauncherControllerRust;

        #[qinvokable]
        fn initialize(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn poll_events(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn launch_instance(self: Pin<&mut LauncherController>, instance_id: &QString);

        #[qinvokable]
        fn stop_instance(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn clear_logs(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn load_instance_logs(self: Pin<&mut LauncherController>, instance_id: &QString);

        #[qinvokable]
        fn analyze_instance_crash(self: Pin<&mut LauncherController>, instance_id: &QString);

        #[qinvokable]
        fn apply_crash_fix(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            action_kind: &QString,
            action_payload: &QString,
        );

        #[qinvokable]
        fn create_instance_full(
            self: Pin<&mut LauncherController>,
            name: &QString,
            mc_version: &QString,
            loader: &QString,
            icon: &QString,
            max_ram_mb: i32,
            jvm_args: &QString,
            pre_launch: &QString,
        );

        #[qinvokable]
        fn update_instance_fields(
            self: Pin<&mut LauncherController>,
            id: &QString,
            name: &QString,
            group_name: &QString,
            icon: &QString,
            favorite: bool,
            min_ram_mb: i32,
            max_ram_mb: i32,
            java_path: &QString,
            jvm_args: &QString,
            pre_launch: &QString,
            post_exit: &QString,
            server_auto_connect: &QString,
            res_width: i32,
            res_height: i32,
            fullscreen: bool,
        );

        #[qinvokable]
        fn duplicate_instance_by_id(self: Pin<&mut LauncherController>, id: &QString);

        #[qinvokable]
        fn delete_instance_by_id(self: Pin<&mut LauncherController>, id: &QString);

        #[qinvokable]
        fn export_instance_async(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            format: &QString,
        );

        #[qinvokable]
        fn import_mrpack_async(
            self: Pin<&mut LauncherController>,
            file_url: &QString,
            custom_name: &QString,
        );

        #[qinvokable]
        fn open_instance_folder(self: Pin<&mut LauncherController>, instance_id: &QString);

        #[qinvokable]
        fn open_launcher_folder(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn open_external_url(self: Pin<&mut LauncherController>, url: &QString);

        #[qinvokable]
        fn add_offline_account(self: Pin<&mut LauncherController>, username: &QString);

        #[qinvokable]
        fn set_active_account(self: Pin<&mut LauncherController>, account_id: &QString);

        #[qinvokable]
        fn remove_account(self: Pin<&mut LauncherController>, account_id: &QString);

        #[qinvokable]
        fn start_microsoft_oauth(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn cancel_microsoft_oauth(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn login_microsoft_direct(self: Pin<&mut LauncherController>, identifier: &QString);

        #[qinvokable]
        fn login_elyby(
            self: Pin<&mut LauncherController>,
            username: &QString,
            password: &QString,
            totp: &QString,
        );

        #[qinvokable]
        fn refresh_account_session(self: Pin<&mut LauncherController>, account_id: &QString);

        #[qinvokable]
        fn load_account_skin_and_capes(self: Pin<&mut LauncherController>, account_id: &QString);

        #[qinvokable]
        fn update_account_skin(
            self: Pin<&mut LauncherController>,
            account_id: &QString,
            skin_input: &QString,
            skin_model: &QString,
        );

        #[qinvokable]
        fn upload_local_skin_file(
            self: Pin<&mut LauncherController>,
            account_id: &QString,
            file_url: &QString,
            skin_model: &QString,
        );

        #[qinvokable]
        fn set_account_cape(
            self: Pin<&mut LauncherController>,
            account_id: &QString,
            cape_id: &QString,
        );

        #[qinvokable]
        fn load_instance_mods(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            kind: &QString,
        );

        #[qinvokable]
        fn toggle_instance_mod(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            filename: &QString,
            kind: &QString,
        );

        #[qinvokable]
        fn delete_instance_mod(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            filename: &QString,
            kind: &QString,
        );

        #[qinvokable]
        fn toggle_mod_pin(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            filename: &QString,
            kind: &QString,
        );

        #[qinvokable]
        fn import_local_mods(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            file_url: &QString,
            kind: &QString,
        );

        #[qinvokable]
        fn check_content_updates(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            kind: &QString,
        );

        #[qinvokable]
        fn update_single_content(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            kind: &QString,
            filename: &QString,
            target_version_id: &QString,
        );

        #[qinvokable]
        fn audit_instance_mods(self: Pin<&mut LauncherController>, instance_id: &QString);

        #[qinvokable]
        fn search_discover(
            self: Pin<&mut LauncherController>,
            provider: &QString,
            query: &QString,
            loader: &QString,
            mc_version: &QString,
            project_type: &QString,
            sort_by: &QString,
        );

        #[qinvokable]
        fn load_project_versions(
            self: Pin<&mut LauncherController>,
            project_id: &QString,
            loader: &QString,
            mc_version: &QString,
        );

        #[qinvokable]
        fn install_discover_item(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            project_id: &QString,
            project_title: &QString,
            project_type: &QString,
            icon_url: &QString,
            loader: &QString,
            mc_version: &QString,
            version_id: &QString,
        );

        #[qinvokable]
        fn fetch_mojang_versions(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn fetch_horizon_status(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn prepare_horizon_runtime(
            self: Pin<&mut LauncherController>,
            allow_java_install: bool,
            force_update: bool,
        );

        #[qinvokable]
        fn detect_java(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn fetch_java_releases(self: Pin<&mut LauncherController>);

        #[qinvokable]
        fn download_java_runtime(
            self: Pin<&mut LauncherController>,
            vendor: &QString,
            major_version: i32,
        );

        #[qinvokable]
        fn save_global_settings(
            self: Pin<&mut LauncherController>,
            min_ram_mb: i32,
            max_ram_mb: i32,
            java_path: &QString,
            jvm_args: &QString,
            concurrent_downloads: i32,
            discord_enabled: bool,
            discord_details: &QString,
            discord_state: &QString,
        );

        #[qinvokable]
        fn save_theme_settings_json(self: Pin<&mut LauncherController>, json_str: &QString);

        #[qinvokable]
        fn show_toast(
            self: Pin<&mut LauncherController>,
            kind: &QString,
            title: &QString,
            message: &QString,
        );

        #[qinvokable]
        fn trigger_burst(self: Pin<&mut LauncherController>, kind: &QString);

        #[qinvokable]
        fn read_local_image_data_url(
            self: Pin<&mut LauncherController>,
            file_url: &QString,
        ) -> QString;

        #[qinvokable]
        fn capture_dir(self: &LauncherController) -> QString;

        #[qinvokable]
        fn exit_app(self: &LauncherController, code: i32);
    }
}

pub struct LauncherControllerRust {
    active_tab: QString,
    active_account_id: QString,
    active_account_name: QString,
    active_account_type: QString,
    active_account_uuid: QString,
    active_account_skin: QString,
    active_account_model: QString,
    accounts_json: QString,
    capes_json: QString,
    device_code_json: QString,
    is_busy_account: bool,
    is_launching: bool,
    playing_instance_id: QString,
    launch_status: QString,
    launch_progress: i32,
    last_log_line: QString,
    logs_json: QString,
    crash_analysis_json: QString,
    is_analyzing_crash: bool,
    mods_json: QString,
    pinned_mods_json: QString,
    mod_updates_json: QString,
    mod_audit_json: QString,
    is_loading_mods: bool,
    is_checking_updates: bool,
    is_auditing_mods: bool,
    discover_hits_json: QString,
    discover_total_hits: i32,
    discover_versions_json: QString,
    is_searching_discover: bool,
    is_loading_versions: bool,
    mojang_versions_json: QString,
    horizon_status_json: QString,
    is_preparing_horizon: bool,
    java_runtimes_json: QString,
    java_releases_json: QString,
    is_scanning_java: bool,
    is_downloading_java: bool,
    config_json: QString,
    theme_settings_json: QString,
    instances_revision: i32,
    last_created_instance_id: QString,
    toast_seq: i32,
    toast_type: QString,
    toast_title: QString,
    toast_message: QString,
    burst_seq: i32,
    burst_kind: QString,
    log_buffer: Vec<String>,
    queue: Arc<QtEventQueue>,
}

impl Default for LauncherControllerRust {
    fn default() -> Self {
        let _ = LauncherManager::ensure_structure();
        let accounts = AccountManager::load_accounts().unwrap_or_default();
        let active = accounts
            .iter()
            .find(|a| a.is_active)
            .or_else(|| accounts.first())
            .cloned();
        let accounts_json = serde_json::to_string(&accounts).unwrap_or_else(|_| "[]".to_string());
        let cfg = LauncherManager::load_config().unwrap_or_default();
        let cfg_json = serde_json::to_string(&cfg).unwrap_or_else(|_| "{}".to_string());
        let theme = load_theme_settings();
        let theme_json = serde_json::to_string(&theme).unwrap_or_else(|_| "{}".to_string());

        Self {
            active_tab: QString::from("instances"),
            active_account_id: QString::from(
                active.as_ref().map(|a| a.id.as_str()).unwrap_or(""),
            ),
            active_account_name: QString::from(
                active
                    .as_ref()
                    .map(|a| a.username.as_str())
                    .unwrap_or("GhostPlayer"),
            ),
            active_account_type: QString::from(
                active
                    .as_ref()
                    .map(|a| a.account_type.as_str())
                    .unwrap_or("Offline"),
            ),
            active_account_uuid: QString::from(
                active.as_ref().map(|a| a.uuid.as_str()).unwrap_or(""),
            ),
            active_account_skin: QString::from(
                active
                    .as_ref()
                    .and_then(|a| a.skin_url.as_deref())
                    .unwrap_or(""),
            ),
            active_account_model: QString::from(
                active
                    .as_ref()
                    .and_then(|a| a.skin_model.as_deref())
                    .unwrap_or("classic"),
            ),
            accounts_json: QString::from(&accounts_json),
            capes_json: QString::from("[]"),
            device_code_json: QString::from(""),
            is_busy_account: false,
            is_launching: false,
            playing_instance_id: QString::from(""),
            launch_status: QString::from("Listo para jugar"),
            launch_progress: 0,
            last_log_line: QString::from(""),
            logs_json: QString::from("[]"),
            crash_analysis_json: QString::from("null"),
            is_analyzing_crash: false,
            mods_json: QString::from("[]"),
            pinned_mods_json: QString::from("[]"),
            mod_updates_json: QString::from("null"),
            mod_audit_json: QString::from("null"),
            is_loading_mods: false,
            is_checking_updates: false,
            is_auditing_mods: false,
            discover_hits_json: QString::from("[]"),
            discover_total_hits: 0,
            discover_versions_json: QString::from("[]"),
            is_searching_discover: false,
            is_loading_versions: false,
            mojang_versions_json: QString::from("[]"),
            horizon_status_json: QString::from("null"),
            is_preparing_horizon: false,
            java_runtimes_json: QString::from("[]"),
            java_releases_json: QString::from("[8,17,21,25]"),
            is_scanning_java: false,
            is_downloading_java: false,
            config_json: QString::from(&cfg_json),
            theme_settings_json: QString::from(&theme_json),
            instances_revision: 0,
            last_created_instance_id: QString::from(""),
            toast_seq: 0,
            toast_type: QString::from("info"),
            toast_title: QString::from(""),
            toast_message: QString::from(""),
            burst_seq: 0,
            burst_kind: QString::from("preview"),
            log_buffer: Vec::new(),
            queue: Arc::new(QtEventQueue::new()),
        }
    }
}

impl qobject::LauncherController {
    fn sync_accounts_list(mut self: Pin<&mut Self>, accounts: Vec<Account>) {
        let active = accounts
            .iter()
            .find(|a| a.is_active)
            .or_else(|| accounts.first())
            .cloned();
        let json = serde_json::to_string(&accounts).unwrap_or_else(|_| "[]".to_string());
        self.as_mut().set_accounts_json(QString::from(&json));
        if let Some(acc) = active {
            let prev_id = self.active_account_id().to_string();
            self.as_mut().set_active_account_id(QString::from(&acc.id));
            self.as_mut()
                .set_active_account_name(QString::from(&acc.username));
            self.as_mut()
                .set_active_account_type(QString::from(&acc.account_type));
            self.as_mut()
                .set_active_account_uuid(QString::from(&acc.uuid));
            self.as_mut().set_active_account_skin(QString::from(
                acc.skin_url.as_deref().unwrap_or(""),
            ));
            self.as_mut().set_active_account_model(QString::from(
                acc.skin_model.as_deref().unwrap_or("classic"),
            ));
            if prev_id != acc.id {
                let id_q = QString::from(&acc.id);
                self.as_mut().load_account_skin_and_capes(&id_q);
            }
        }
    }

    pub fn initialize(mut self: Pin<&mut Self>) {
        let acc_id = self.active_account_id().to_string();
        if !acc_id.is_empty() {
            let qid = QString::from(&acc_id);
            self.as_mut().load_account_skin_and_capes(&qid);
        }
        self.as_mut().fetch_mojang_versions();
        self.as_mut().detect_java();
    }

    pub fn poll_events(mut self: Pin<&mut Self>) {
        let core_events = self.rust().queue.drain_core();
        let mut logs_dirty = false;
        for ev in core_events {
            match ev {
                CoreEvent::LaunchProgress(p) => {
                    let pct = if p.total > 0 {
                        ((p.current as f64 / p.total as f64) * 100.0).round() as i32
                    } else {
                        50
                    };
                    self.as_mut().set_launch_progress(pct.clamp(0, 100));
                    self.as_mut()
                        .set_launch_status(QString::from(&format!("{}: {}", p.stage, p.detail)));
                }
                CoreEvent::ModpackProgress(mp) => {
                    let pct = if mp.total > 0 {
                        ((mp.current as f64 / mp.total as f64) * 100.0).round() as i32
                    } else {
                        50
                    };
                    self.as_mut().set_is_launching(true);
                    self.as_mut().set_launch_progress(pct.clamp(0, 100));
                    self.as_mut().set_launch_status(QString::from(&format!(
                        "Instalando ({}/{}): {}",
                        mp.current, mp.total, mp.filename
                    )));
                }
                CoreEvent::GameLog(ev) => {
                    self.as_mut().set_last_log_line(QString::from(&ev.line));
                    let buf = &mut self.as_mut().rust_mut().log_buffer;
                    buf.push(ev.line);
                    if buf.len() > 800 {
                        let excess = buf.len() - 800;
                        buf.drain(0..excess);
                    }
                    logs_dirty = true;
                }
                CoreEvent::GameExited => {
                    self.as_mut().set_is_launching(false);
                    self.as_mut().set_playing_instance_id(QString::from(""));
                    self.as_mut().set_launch_progress(0);
                    self.as_mut()
                        .set_launch_status(QString::from("Sesión finalizada"));
                }
            }
        }
        if logs_dirty {
            let json =
                serde_json::to_string(&self.rust().log_buffer).unwrap_or_else(|_| "[]".to_string());
            self.as_mut().set_logs_json(QString::from(&json));
        }

        let ui_updates = self.rust().queue.drain_ui();
        for up in ui_updates {
            match up {
                AsyncUiUpdate::AccountsUpdated(accs) => {
                    self.as_mut().sync_accounts_list(accs);
                }
                AsyncUiUpdate::AccountSkinAndCapes {
                    account_id,
                    skin_data_url,
                    capes_json,
                } => {
                    if self.active_account_id().to_string() == account_id {
                        if let Some(skin) = skin_data_url {
                            if !skin.is_empty() {
                                self.as_mut().set_active_account_skin(QString::from(&skin));
                            }
                        }
                        self.as_mut().set_capes_json(QString::from(&capes_json));
                    }
                }
                AsyncUiUpdate::DeviceCodeReady(json) => {
                    self.as_mut().set_device_code_json(QString::from(&json));
                }
                AsyncUiUpdate::DeviceCodeCleared => {
                    self.as_mut().set_device_code_json(QString::from(""));
                }
                AsyncUiUpdate::AccountBusy(b) => {
                    self.as_mut().set_is_busy_account(b);
                }
                AsyncUiUpdate::InstancesChanged { select_id } => {
                    self.as_mut().set_is_launching(false);
                    self.as_mut().set_launch_progress(0);
                    if let Some(sid) = select_id {
                        self.as_mut()
                            .set_last_created_instance_id(QString::from(&sid));
                    }
                    let rev = self.instances_revision().wrapping_add(1);
                    self.as_mut().set_instances_revision(rev);
                }
                AsyncUiUpdate::ModsLoaded {
                    mods_json,
                    pinned_json,
                } => {
                    self.as_mut().set_mods_json(QString::from(&mods_json));
                    self.as_mut()
                        .set_pinned_mods_json(QString::from(&pinned_json));
                    self.as_mut().set_is_loading_mods(false);
                }
                AsyncUiUpdate::ModsLoading(b) => {
                    self.as_mut().set_is_loading_mods(b);
                }
                AsyncUiUpdate::ModUpdatesLoaded(json) => {
                    self.as_mut().set_mod_updates_json(QString::from(&json));
                    self.as_mut().set_is_checking_updates(false);
                }
                AsyncUiUpdate::CheckingUpdates(b) => {
                    self.as_mut().set_is_checking_updates(b);
                }
                AsyncUiUpdate::ModAuditLoaded(json) => {
                    self.as_mut().set_mod_audit_json(QString::from(&json));
                    self.as_mut().set_is_auditing_mods(false);
                }
                AsyncUiUpdate::AuditingMods(b) => {
                    self.as_mut().set_is_auditing_mods(b);
                }
                AsyncUiUpdate::DiscoverHits {
                    hits_json,
                    total_hits,
                } => {
                    self.as_mut()
                        .set_discover_hits_json(QString::from(&hits_json));
                    self.as_mut().set_discover_total_hits(total_hits);
                    self.as_mut().set_is_searching_discover(false);
                }
                AsyncUiUpdate::SearchingDiscover(b) => {
                    self.as_mut().set_is_searching_discover(b);
                }
                AsyncUiUpdate::DiscoverVersions(json) => {
                    self.as_mut()
                        .set_discover_versions_json(QString::from(&json));
                    self.as_mut().set_is_loading_versions(false);
                }
                AsyncUiUpdate::LoadingVersions(b) => {
                    self.as_mut().set_is_loading_versions(b);
                }
                AsyncUiUpdate::MojangVersions(json) => {
                    self.as_mut()
                        .set_mojang_versions_json(QString::from(&json));
                }
                AsyncUiUpdate::HorizonStatus(json) => {
                    self.as_mut()
                        .set_horizon_status_json(QString::from(&json));
                    self.as_mut().set_is_preparing_horizon(false);
                }
                AsyncUiUpdate::PreparingHorizon(b) => {
                    self.as_mut().set_is_preparing_horizon(b);
                }
                AsyncUiUpdate::JavaRuntimes(json) => {
                    self.as_mut().set_java_runtimes_json(QString::from(&json));
                    self.as_mut().set_is_scanning_java(false);
                }
                AsyncUiUpdate::ScanningJava(b) => {
                    self.as_mut().set_is_scanning_java(b);
                }
                AsyncUiUpdate::JavaReleases(json) => {
                    self.as_mut().set_java_releases_json(QString::from(&json));
                }
                AsyncUiUpdate::DownloadingJava(b) => {
                    self.as_mut().set_is_downloading_java(b);
                }
                AsyncUiUpdate::InstanceLogs(lines) => {
                    self.as_mut().rust_mut().log_buffer = lines;
                    let json = serde_json::to_string(&self.rust().log_buffer)
                        .unwrap_or_else(|_| "[]".to_string());
                    self.as_mut().set_logs_json(QString::from(&json));
                }
                AsyncUiUpdate::CrashAnalysis(json) => {
                    self.as_mut()
                        .set_crash_analysis_json(QString::from(&json));
                    self.as_mut().set_is_analyzing_crash(false);
                }
                AsyncUiUpdate::AnalyzingCrash(b) => {
                    self.as_mut().set_is_analyzing_crash(b);
                }
                AsyncUiUpdate::Toast {
                    kind,
                    title,
                    message,
                } => {
                    self.as_mut().set_toast_type(QString::from(&kind));
                    self.as_mut().set_toast_title(QString::from(&title));
                    self.as_mut().set_toast_message(QString::from(&message));
                    let next = self.toast_seq().wrapping_add(1);
                    self.as_mut().set_toast_seq(next);
                }
                AsyncUiUpdate::Burst(kind) => {
                    self.as_mut().set_burst_kind(QString::from(&kind));
                    let next = self.burst_seq().wrapping_add(1);
                    self.as_mut().set_burst_seq(next);
                }
            }
        }
    }

    pub fn launch_instance(mut self: Pin<&mut Self>, instance_id: &QString) {
        if *self.is_launching() || !self.playing_instance_id().to_string().is_empty() {
            return;
        }
        let target_id = instance_id.to_string();
        if target_id.is_empty() {
            return;
        }
        let instances = LauncherManager::load_instances().unwrap_or_default();
        let Some(instance) = instances.into_iter().find(|i| i.id == target_id) else {
            self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from("Instancia no encontrada"),
                &QString::from(&target_id),
            );
            return;
        };

        self.as_mut().rust_mut().log_buffer.clear();
        self.as_mut().set_logs_json(QString::from("[]"));
        self.as_mut().set_is_launching(true);
        self.as_mut().set_playing_instance_id(QString::from(&target_id));
        self.as_mut().set_launch_progress(2);
        self.as_mut()
            .set_launch_status(QString::from(&format!("Iniciando {}...", instance.name)));
        self.as_mut().trigger_burst(&QString::from("launch"));

        let queue = self.rust().queue.clone();
        let sink: SharedEventSink = queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_multi_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                let sink_task = sink.clone();
                let res = rt.block_on(async move {
                    if instance.loader.eq_ignore_ascii_case("horizon") {
                        HorizonManager::launch_instance(sink_task, instance).await
                    } else {
                        GameEngine::launch_game_real(sink_task, instance).await
                    }
                });
                if let Err(err) = res {
                    GameEngine::emit_log(sink.as_ref(), &format!("[ERROR] {err}"), "ERROR");
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: "Error al iniciar Minecraft".to_string(),
                        message: err,
                    });
                    sink.emit(CoreEvent::GameExited);
                }
            } else {
                sink.emit(CoreEvent::GameExited);
            }
        });
    }

    pub fn stop_instance(mut self: Pin<&mut Self>) {
        let _ = GameEngine::kill_running_game();
        self.as_mut().set_is_launching(false);
        self.as_mut().set_playing_instance_id(QString::from(""));
        self.as_mut().set_launch_progress(0);
        self.as_mut()
            .set_launch_status(QString::from("Instancia detenida"));
    }

    pub fn clear_logs(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().log_buffer.clear();
        self.as_mut().set_logs_json(QString::from("[]"));
        self.as_mut().set_last_log_line(QString::from(""));
    }

    pub fn load_instance_logs(self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            if let Ok(dir) = InstanceManager::get_instance_dir(&id) {
                let log_path = dir.join("logs").join("latest.log");
                if let Ok(text) = fs::read_to_string(&log_path) {
                    let mut lines: Vec<String> = text.lines().map(ToString::to_string).collect();
                    if lines.len() > 800 {
                        lines = lines.split_off(lines.len() - 800);
                    }
                    queue.push_ui(AsyncUiUpdate::InstanceLogs(lines));
                }
            }
        });
    }

    pub fn analyze_instance_crash(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_analyzing_crash(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            match ghostty_core::diagnostics::analyze_instance_crash(&id) {
                Ok(res) => {
                    let json = serde_json::to_string(&res).unwrap_or_else(|_| "null".to_string());
                    queue.push_ui(AsyncUiUpdate::CrashAnalysis(json));
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::AnalyzingCrash(false));
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: "Error analizando crash".to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn apply_crash_fix(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        action_kind: &QString,
        action_payload: &QString,
    ) {
        let id = instance_id.to_string();
        let kind = action_kind.to_string();
        let payload = action_payload.to_string();

        if kind == "open_mods" {
            self.as_mut().set_active_tab(QString::from("mods"));
            return;
        }
        if kind == "install_java" {
            let major = payload.parse::<i32>().unwrap_or(21);
            self.as_mut()
                .download_java_runtime(&QString::from("temurin"), major);
            return;
        }
        let instances = LauncherManager::load_instances().unwrap_or_default();
        if let Some(mut inst) = instances.into_iter().find(|i| i.id == id) {
            if kind == "switch_java" {
                inst.java_path = payload.clone();
            } else if kind == "bump_ram_capped" {
                if let Ok(ram) = payload.parse::<u64>() {
                    inst.max_ram_mb = Some(ram);
                }
            }
            if InstanceManager::update_instance(inst).is_ok() {
                let rev = self.instances_revision().wrapping_add(1);
                self.as_mut().set_instances_revision(rev);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Corrección aplicada"),
                    &QString::from(&payload),
                );
            }
        }
    }

    pub fn create_instance_full(
        mut self: Pin<&mut Self>,
        name: &QString,
        mc_version: &QString,
        loader: &QString,
        icon: &QString,
        max_ram_mb: i32,
        jvm_args: &QString,
        pre_launch: &QString,
    ) {
        let name_s = name.to_string().trim().to_string();
        let mc_s = mc_version.to_string().trim().to_string();
        let loader_s = loader.to_string().trim().to_string();
        let icon_s = {
            let s = icon.to_string().trim().to_string();
            if s.is_empty() {
                "minecraft".to_string()
            } else {
                s
            }
        };
        let ram = max_ram_mb.max(1024) as u64;
        let jvm_opt = {
            let s = jvm_args.to_string().trim().to_string();
            if s.is_empty() { None } else { Some(s) }
        };
        let pre_opt = {
            let s = pre_launch.to_string().trim().to_string();
            if s.is_empty() { None } else { Some(s) }
        };

        if name_s.is_empty() {
            self.as_mut().show_toast(
                &QString::from("warning"),
                &QString::from("Nombre requerido"),
                &QString::from("Introduce un nombre para la nueva estancia."),
            );
            return;
        }

        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            let res = if let Ok(rt) = rt {
                rt.block_on(async {
                    let mut loader_version: Option<String> = None;
                    let loader_lower = loader_s.to_ascii_lowercase();
                    if loader_lower == "forge" || loader_lower == "neoforge" {
                        let id = ghostty_core::forge::ForgeInstaller::install(
                            &mc_s,
                            &loader_lower,
                            None,
                        )
                        .await?;
                        loader_version = Some(if loader_lower == "forge" {
                            id.trim_start_matches(&format!("{mc_s}-forge-")).to_string()
                        } else {
                            id.trim_start_matches("neoforge-").to_string()
                        });
                    }
                    InstanceManager::create_instance(
                        name_s.clone(),
                        mc_s,
                        loader_s,
                        loader_version,
                        Some(icon_s),
                        Some(1024),
                        Some(ram),
                        jvm_opt,
                        pre_opt,
                    )
                })
            } else {
                Err("No se pudo iniciar runtime Tokio".to_string())
            };

            match res {
                Ok(inst) => {
                    queue.push_ui(AsyncUiUpdate::InstancesChanged {
                        select_id: Some(inst.id),
                    });
                    queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: "Estancia creada".to_string(),
                        message: format!("\"{}\" está lista para jugar.", inst.name),
                    });
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: "Error al crear estancia".to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn update_instance_fields(
        mut self: Pin<&mut Self>,
        id: &QString,
        name: &QString,
        group_name: &QString,
        icon: &QString,
        favorite: bool,
        min_ram_mb: i32,
        max_ram_mb: i32,
        java_path: &QString,
        jvm_args: &QString,
        pre_launch: &QString,
        post_exit: &QString,
        server_auto_connect: &QString,
        res_width: i32,
        res_height: i32,
        fullscreen: bool,
    ) {
        let target_id = id.to_string();
        let instances = LauncherManager::load_instances().unwrap_or_default();
        let Some(mut inst) = instances.into_iter().find(|i| i.id == target_id) else {
            return;
        };

        let n = name.to_string().trim().to_string();
        if !n.is_empty() {
            inst.name = n;
        }
        let g = group_name.to_string().trim().to_string();
        inst.group = if g.is_empty() { None } else { Some(g) };
        let ic = icon.to_string().trim().to_string();
        if !ic.is_empty() {
            inst.icon = Some(ic);
        }
        inst.favorite = favorite;
        inst.min_ram_mb = Some(min_ram_mb.max(512) as u64);
        inst.max_ram_mb = Some(max_ram_mb.max(1024) as u64);

        inst.java_path = java_path.to_string().trim().to_string();
        inst.custom_jvm_args = jvm_args.to_string().trim().to_string();

        let pr = pre_launch.to_string().trim().to_string();
        inst.pre_launch_hook = if pr.is_empty() { None } else { Some(pr) };

        let po = post_exit.to_string().trim().to_string();
        inst.post_exit_command = if po.is_empty() { None } else { Some(po) };

        let sv = server_auto_connect.to_string().trim().to_string();
        inst.server_auto_connect = if sv.is_empty() {
            None
        } else {
            Some(serde_json::Value::String(sv))
        };

        inst.resolution = Some(serde_json::json!({
            "width": res_width.max(640),
            "height": res_height.max(480),
            "fullscreen": fullscreen,
        }));

        match InstanceManager::update_instance(inst.clone()) {
            Ok(_) => {
                let rev = self.instances_revision().wrapping_add(1);
                self.as_mut().set_instances_revision(rev);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Ajustes guardados"),
                    &QString::from(&format!("Configuración sincronizada con \"{}\".", inst.name)),
                );
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from("Error al guardar"),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn duplicate_instance_by_id(mut self: Pin<&mut Self>, id: &QString) {
        let target_id = id.to_string();
        match InstanceManager::duplicate_instance(&target_id) {
            Ok(dup) => {
                self.as_mut()
                    .set_last_created_instance_id(QString::from(&dup.id));
                let rev = self.instances_revision().wrapping_add(1);
                self.as_mut().set_instances_revision(rev);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Instancia duplicada"),
                    &QString::from(&dup.name),
                );
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from("Error al duplicar"),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn delete_instance_by_id(mut self: Pin<&mut Self>, id: &QString) {
        let target_id = id.to_string();
        match InstanceManager::delete_instance(&target_id) {
            Ok(_) => {
                let rev = self.instances_revision().wrapping_add(1);
                self.as_mut().set_instances_revision(rev);
                self.as_mut().show_toast(
                    &QString::from("info"),
                    &QString::from("Instancia eliminada"),
                    &QString::from("Los archivos de la estancia fueron eliminados."),
                );
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from("Error al eliminar"),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn export_instance_async(
        self: Pin<&mut Self>,
        instance_id: &QString,
        format: &QString,
    ) {
        let id = instance_id.to_string();
        let fmt = format.to_string();
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(ghostty_core::export::export(&id, &fmt)) {
                    Ok(out_path) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: format!("Exportado ({})", fmt.to_uppercase()),
                            message: out_path,
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error al exportar".to_string(),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn import_mrpack_async(
        self: Pin<&mut Self>,
        file_url: &QString,
        custom_name: &QString,
    ) {
        let path = clean_file_url(&file_url.to_string());
        let cname = {
            let s = custom_name.to_string().trim().to_string();
            if s.is_empty() { None } else { Some(s) }
        };
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_multi_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(ModpackEngine::import_mrpack(
                    queue.as_ref(),
                    &path,
                    cname,
                    None,
                )) {
                    Ok(inst) => {
                        queue.push_ui(AsyncUiUpdate::InstancesChanged {
                            select_id: Some(inst.id),
                        });
                        queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: "Modpack importado".to_string(),
                            message: inst.name,
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error al importar modpack".to_string(),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn open_instance_folder(self: Pin<&mut Self>, instance_id: &QString) {
        if let Ok(dir) = InstanceManager::get_instance_dir(&instance_id.to_string()) {
            let _ = std::fs::create_dir_all(&dir);
            spawn_host_open(&dir.to_string_lossy());
        }
    }

    pub fn open_launcher_folder(self: Pin<&mut Self>) {
        if let Ok(dir) = LauncherManager::get_root_dir() {
            let _ = LauncherManager::ensure_structure();
            spawn_host_open(&dir.to_string_lossy());
        }
    }

    pub fn open_external_url(self: Pin<&mut Self>, url: &QString) {
        let u = url.to_string();
        if u.starts_with("https://") || u.starts_with("http://") {
            spawn_host_open(&u);
        }
    }

    pub fn add_offline_account(mut self: Pin<&mut Self>, username: &QString) {
        let name = username.to_string().trim().to_string();
        if name.is_empty() {
            return;
        }
        match AccountManager::add_account(&name) {
            Ok(accs) => {
                self.as_mut().sync_accounts_list(accs);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Cuenta Offline creada"),
                    &QString::from(&name),
                );
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from("Error creando cuenta"),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn set_active_account(mut self: Pin<&mut Self>, account_id: &QString) {
        let id = account_id.to_string();
        if let Ok(accs) = AccountManager::set_active_account(&id) {
            self.as_mut().sync_accounts_list(accs);
        }
    }

    pub fn remove_account(mut self: Pin<&mut Self>, account_id: &QString) {
        let id = account_id.to_string();
        if let Ok(accs) = AccountManager::remove_account(&id) {
            self.as_mut().sync_accounts_list(accs);
        }
    }

    pub fn start_microsoft_oauth(mut self: Pin<&mut Self>) {
        if *self.is_busy_account() {
            return;
        }
        self.rust()
            .queue
            .oauth_cancelled
            .store(false, Ordering::Release);
        self.as_mut().set_is_busy_account(true);
        let queue = self.rust().queue.clone();
        shared_runtime().spawn(async move {
            match AccountManager::iniciar_oauth_dispositivo().await {
                Ok(dc) => {
                    let json = serde_json::to_string(&dc).unwrap_or_else(|_| "".to_string());
                    spawn_host_open(&dc.verification_uri);
                    queue.push_ui(AsyncUiUpdate::DeviceCodeReady(json));
                    queue.push_ui(AsyncUiUpdate::AccountBusy(false));

                    match AccountManager::esperar_autorizacion_microsoft(
                        &dc.device_code,
                        dc.interval,
                    )
                    .await
                    {
                        Ok(acc) => {
                            if queue.oauth_cancelled.load(Ordering::Acquire) {
                                return;
                            }
                            queue.push_ui(AsyncUiUpdate::DeviceCodeCleared);
                            if let Ok(accs) = AccountManager::load_accounts() {
                                queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                            }
                            queue.push_ui(AsyncUiUpdate::Toast {
                                kind: "success".to_string(),
                                title: "Cuenta Microsoft vinculada".to_string(),
                                message: acc.username,
                            });
                        }
                        Err(e) => {
                            if queue.oauth_cancelled.load(Ordering::Acquire) {
                                return;
                            }
                            queue.push_ui(AsyncUiUpdate::DeviceCodeCleared);
                            queue.push_ui(AsyncUiUpdate::Toast {
                                kind: "error".to_string(),
                                title: "OAuth Microsoft cancelado o expirado".to_string(),
                                message: e,
                            });
                        }
                    }
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::AccountBusy(false));
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: "Error iniciando Microsoft OAuth".to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn cancel_microsoft_oauth(mut self: Pin<&mut Self>) {
        self.rust()
            .queue
            .oauth_cancelled
            .store(true, Ordering::Release);
        self.as_mut().set_device_code_json(QString::from(""));
        self.as_mut().set_is_busy_account(false);
    }

    pub fn login_microsoft_direct(mut self: Pin<&mut Self>, identifier: &QString) {
        let ident = identifier.to_string().trim().to_string();
        if ident.is_empty() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(AccountManager::login_microsoft(&ident)) {
                    Ok(accs) => {
                        queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: "Cuenta Microsoft vinculada".to_string(),
                            message: ident,
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error vinculando cuenta".to_string(),
                            message: e,
                        });
                    }
                }
            }
            queue.push_ui(AsyncUiUpdate::AccountBusy(false));
        });
    }

    pub fn login_elyby(
        mut self: Pin<&mut Self>,
        username: &QString,
        password: &QString,
        totp: &QString,
    ) {
        let u = username.to_string().trim().to_string();
        let p = password.to_string();
        let t = {
            let s = totp.to_string().trim().to_string();
            if s.is_empty() { None } else { Some(s) }
        };
        if u.is_empty() || p.is_empty() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(AccountManager::login_elyby(&u, &p, t)) {
                    Ok(accs) => {
                        queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: "Conectado a Ely.by".to_string(),
                            message: u,
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error de inicio Ely.by".to_string(),
                            message: e,
                        });
                    }
                }
            }
            queue.push_ui(AsyncUiUpdate::AccountBusy(false));
        });
    }

    pub fn refresh_account_session(mut self: Pin<&mut Self>, account_id: &QString) {
        let id = account_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(AccountManager::refresh_account_session(&id)) {
                    Ok(accs) => {
                        queue.push_ui(AsyncUiUpdate::AccountsUpdated(accs));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: "Sesión renovada".to_string(),
                            message: "El token de autenticación se ha verificado y renovado.".to_string(),
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "warning".to_string(),
                            title: "No se pudo renovar sesión".to_string(),
                            message: e,
                        });
                    }
                }
            }
            queue.push_ui(AsyncUiUpdate::AccountBusy(false));
        });
    }

    pub fn load_account_skin_and_capes(self: Pin<&mut Self>, account_id: &QString) {
        let id = account_id.to_string();
        if id.is_empty() {
            return;
        }
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                rt.block_on(async {
                    let skin_data_url = ghostty_core::capes::skin_url(&id).await.ok().flatten();
                    let capes = ghostty_core::capes::list(&id).await.unwrap_or_default();
                    let capes_json =
                        serde_json::to_string(&capes).unwrap_or_else(|_| "[]".to_string());
                    queue.push_ui(AsyncUiUpdate::AccountSkinAndCapes {
                        account_id: id,
                        skin_data_url,
                        capes_json,
                    });
                });
            }
        });
    }

    pub fn update_account_skin(
        mut self: Pin<&mut Self>,
        account_id: &QString,
        skin_input: &QString,
        skin_model: &QString,
    ) {
        let id = account_id.to_string();
        let raw = skin_input.to_string().trim().to_string();
        let model = skin_model.to_string();
        let skin_url = if raw.is_empty() {
            None
        } else if raw.starts_with("http://")
            || raw.starts_with("https://")
            || raw.starts_with("data:image/")
            || raw.starts_with("mc-user:")
        {
            Some(raw)
        } else {
            Some(format!("mc-user:{raw}"))
        };
        if let Ok(accs) = AccountManager::update_skin(&id, skin_url, Some(model)) {
            self.as_mut().sync_accounts_list(accs);
            let qid = QString::from(&id);
            self.as_mut().load_account_skin_and_capes(&qid);
            self.as_mut().show_toast(
                &QString::from("success"),
                &QString::from("Skin actualizada"),
                &QString::from("El modelo 3D y avatar han sido actualizados."),
            );
        }
    }

    pub fn upload_local_skin_file(
        mut self: Pin<&mut Self>,
        account_id: &QString,
        file_url: &QString,
        skin_model: &QString,
    ) {
        let data_url = self.as_mut().read_local_image_data_url(file_url);
        if !data_url.to_string().is_empty() {
            self.update_account_skin(account_id, &data_url, skin_model);
        }
    }

    pub fn set_account_cape(
        self: Pin<&mut Self>,
        account_id: &QString,
        cape_id: &QString,
    ) {
        let id = account_id.to_string();
        let cid = {
            let s = cape_id.to_string().trim().to_string();
            if s.is_empty() { None } else { Some(s) }
        };
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                rt.block_on(async {
                    match ghostty_core::capes::set(&id, cid).await {
                        Ok(capes) => {
                            let capes_json =
                                serde_json::to_string(&capes).unwrap_or_else(|_| "[]".to_string());
                            queue.push_ui(AsyncUiUpdate::AccountSkinAndCapes {
                                account_id: id,
                                skin_data_url: None,
                                capes_json,
                            });
                            queue.push_ui(AsyncUiUpdate::Toast {
                                kind: "success".to_string(),
                                title: "Capa actualizada".to_string(),
                                message: "Sincronizado con el perfil de Minecraft.".to_string(),
                            });
                        }
                        Err(e) => {
                            queue.push_ui(AsyncUiUpdate::Toast {
                                kind: "error".to_string(),
                                title: "Error cambiando capa".to_string(),
                                message: e,
                            });
                        }
                    }
                });
            }
        });
    }

    pub fn load_instance_mods(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        kind: &QString,
    ) {
        let id = instance_id.to_string();
        let k = {
            let s = kind.to_string();
            if s.is_empty() { "mods".to_string() } else { s }
        };
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_loading_mods(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let mut mods = InstanceManager::list_content(&id, &k).unwrap_or_default();
            let filenames: Vec<String> = mods.iter().map(|m| m.filename.clone()).collect();
            for (fname, icon_opt) in InstanceManager::mod_icons(&id, &filenames, &k) {
                if let Some(ic) = icon_opt {
                    if let Some(m) = mods.iter_mut().find(|m| m.filename == fname) {
                        m.icon = Some(ic);
                    }
                }
            }
            let pinned = ModrinthClient::get_pinned_content(&id, &k).unwrap_or_default();
            let mods_json = serde_json::to_string(&mods).unwrap_or_else(|_| "[]".to_string());
            let pinned_json = serde_json::to_string(&pinned).unwrap_or_else(|_| "[]".to_string());
            queue.push_ui(AsyncUiUpdate::ModsLoaded {
                mods_json,
                pinned_json,
            });
        });
    }

    pub fn toggle_instance_mod(
        self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
        kind: &QString,
    ) {
        let id = instance_id.to_string();
        let fname = filename.to_string();
        let k = kind.to_string();
        if InstanceManager::toggle_content(&id, &fname, &k).is_ok() {
            self.load_instance_mods(instance_id, kind);
        }
    }

    pub fn delete_instance_mod(
        self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
        kind: &QString,
    ) {
        let id = instance_id.to_string();
        let fname = filename.to_string();
        let k = kind.to_string();
        if InstanceManager::delete_content(&id, &fname, &k).is_ok() {
            self.load_instance_mods(instance_id, kind);
        }
    }

    pub fn toggle_mod_pin(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
        kind: &QString,
    ) {
        let id = instance_id.to_string();
        let fname = filename.to_string();
        let k = kind.to_string();
        if let Ok(pinned) = ModrinthClient::toggle_content_pin(&id, &fname, &k) {
            let json = serde_json::to_string(&pinned).unwrap_or_else(|_| "[]".to_string());
            self.as_mut().set_pinned_mods_json(QString::from(&json));
        }
    }

    pub fn import_local_mods(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        file_url: &QString,
        kind: &QString,
    ) {
        let id = instance_id.to_string();
        let path = clean_file_url(&file_url.to_string())
            .to_string_lossy()
            .to_string();
        match InstanceManager::import_local_content(&id, &[path]) {
            Ok(imported) => {
                self.as_mut().load_instance_mods(instance_id, kind);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Archivo importado"),
                    &QString::from(&format!("{} elemento(s) añadidos.", imported.len())),
                );
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from("Error importando archivo"),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn check_content_updates(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        kind: &QString,
    ) {
        let id = instance_id.to_string();
        let k = kind.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_checking_updates(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(ModrinthClient::check_content_updates(&id, &k)) {
                    Ok(res) => {
                        let count = res.updates.len();
                        let json =
                            serde_json::to_string(&res).unwrap_or_else(|_| "null".to_string());
                        queue.push_ui(AsyncUiUpdate::ModUpdatesLoaded(json));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "info".to_string(),
                            title: "Revisión completada".to_string(),
                            message: format!("{count} actualización(es) disponible(s)."),
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::CheckingUpdates(false));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error buscando actualizaciones".to_string(),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn update_single_content(
        self: Pin<&mut Self>,
        instance_id: &QString,
        kind: &QString,
        filename: &QString,
        target_version_id: &QString,
    ) {
        let id = instance_id.to_string();
        let k = kind.to_string();
        let fname = filename.to_string();
        let ver = target_version_id.to_string();
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(ModrinthClient::update_content_item(&id, &k, &fname, &ver)) {
                    Ok(res) => {
                        let mods = InstanceManager::list_content(&id, &k).unwrap_or_default();
                        let pinned =
                            ModrinthClient::get_pinned_content(&id, &k).unwrap_or_default();
                        queue.push_ui(AsyncUiUpdate::ModsLoaded {
                            mods_json: serde_json::to_string(&mods)
                                .unwrap_or_else(|_| "[]".to_string()),
                            pinned_json: serde_json::to_string(&pinned)
                                .unwrap_or_else(|_| "[]".to_string()),
                        });
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: "Actualizado".to_string(),
                            message: format!("{} -> v{}", res.updated_file.filename, res.version_number),
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error al actualizar".to_string(),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn audit_instance_mods(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_auditing_mods(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            match ghostty_core::diagnostics::audit_instance_mods(&id) {
                Ok(report) => {
                    let json =
                        serde_json::to_string(&report).unwrap_or_else(|_| "null".to_string());
                    queue.push_ui(AsyncUiUpdate::ModAuditLoaded(json));
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::AuditingMods(false));
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: "Error auditando mods".to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn search_discover(
        mut self: Pin<&mut Self>,
        provider: &QString,
        query: &QString,
        loader: &QString,
        mc_version: &QString,
        project_type: &QString,
        sort_by: &QString,
    ) {
        let prov = {
            let s = provider.to_string().trim().to_lowercase();
            if s.is_empty() {
                "modrinth".to_string()
            } else {
                s
            }
        };
        let mut q = query.to_string();
        let pt_raw = project_type.to_string();
        let pt_str = if pt_raw.is_empty() {
            "mod".to_string()
        } else {
            pt_raw
        };
        if prov == "ftb" {
            let trimmed = q.trim();
            if trimmed.is_empty() && pt_str == "modpack" {
                q = "ftb".to_string();
            } else if !trimmed.is_empty() && !trimmed.to_lowercase().contains("ftb") {
                q = format!("{trimmed} ftb");
            }
        }
        let l = {
            let s = loader.to_string();
            if s.is_empty() || s == "all" {
                None
            } else {
                Some(s)
            }
        };
        let v = {
            let s = mc_version.to_string();
            if s.is_empty() || s == "all" {
                None
            } else {
                Some(s)
            }
        };
        let pt = Some(pt_str);
        let idx = {
            let s = sort_by.to_string();
            if prov == "ftb" {
                Some("downloads".to_string())
            } else if s.is_empty() {
                Some("downloads".to_string())
            } else {
                Some(s)
            }
        };

        self.as_mut().set_is_searching_discover(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(ModrinthClient::search_mods(
                    &q,
                    l.as_deref(),
                    v.as_deref(),
                    pt.as_deref(),
                    36,
                    0,
                    idx.as_deref(),
                )) {
                    Ok(res) => {
                        let hits_json =
                            serde_json::to_string(&res.hits).unwrap_or_else(|_| "[]".to_string());
                        queue.push_ui(AsyncUiUpdate::DiscoverHits {
                            hits_json,
                            total_hits: res.total_hits as i32,
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::SearchingDiscover(false));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: format!("Error buscando en {}", prov.to_uppercase()),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn load_project_versions(
        mut self: Pin<&mut Self>,
        project_id: &QString,
        loader: &QString,
        mc_version: &QString,
    ) {
        let pid = project_id.to_string();
        let l = {
            let s = loader.to_string();
            if s.is_empty() || s == "all" || s == "vanilla" {
                None
            } else {
                Some(s)
            }
        };
        let v = {
            let s = mc_version.to_string();
            if s.is_empty() || s == "all" {
                None
            } else {
                Some(s)
            }
        };
        self.as_mut().set_is_loading_versions(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(ModrinthClient::get_project_versions(
                    &pid,
                    l.as_deref(),
                    v.as_deref(),
                )) {
                    Ok(vers) => {
                        let json =
                            serde_json::to_string(&vers).unwrap_or_else(|_| "[]".to_string());
                        queue.push_ui(AsyncUiUpdate::DiscoverVersions(json));
                    }
                    Err(_) => {
                        queue.push_ui(AsyncUiUpdate::DiscoverVersions("[]".to_string()));
                    }
                }
            }
        });
    }

    pub fn install_discover_item(
        self: Pin<&mut Self>,
        instance_id: &QString,
        project_id: &QString,
        project_title: &QString,
        project_type: &QString,
        icon_url: &QString,
        loader: &QString,
        mc_version: &QString,
        version_id: &QString,
    ) {
        let inst_id = instance_id.to_string();
        let pid = project_id.to_string();
        let title = project_title.to_string();
        let ptype = project_type.to_string();
        let icon = {
            let s = icon_url.to_string();
            if s.is_empty() { None } else { Some(s) }
        };
        let l = {
            let s = loader.to_string();
            if s.is_empty() || s == "all" || s == "vanilla" {
                None
            } else {
                Some(s)
            }
        };
        let v = {
            let s = mc_version.to_string();
            if s.is_empty() || s == "all" {
                None
            } else {
                Some(s)
            }
        };
        let target_vid = version_id.to_string();
        let queue = self.rust().queue.clone();

        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_multi_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                rt.block_on(async {
                    let vers = match ModrinthClient::get_project_versions(
                        &pid,
                        l.as_deref(),
                        v.as_deref(),
                    )
                    .await
                    {
                        Ok(list) if !list.is_empty() => list,
                        _ => ModrinthClient::get_project_versions(&pid, None, None)
                            .await
                            .unwrap_or_default(),
                    };

                    let chosen = if !target_vid.is_empty() {
                        vers.iter()
                            .find(|ver| ver.id == target_vid)
                            .or_else(|| vers.first())
                    } else {
                        vers.first()
                    };

                    let Some(ver) = chosen else {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "warning".to_string(),
                            title: "Sin versión compatible".to_string(),
                            message: format!("No se encontró archivo compatible para {title}."),
                        });
                        return;
                    };
                    let Some(file) = ver.files.iter().find(|f| f.primary).or_else(|| ver.files.first())
                    else {
                        return;
                    };

                    if ptype == "modpack" || file.filename.ends_with(".mrpack") {
                        match ModpackEngine::install_online_modpack(
                            queue.as_ref(),
                            &file.url,
                            Some(title.clone()),
                            icon,
                        )
                        .await
                        {
                            Ok(inst) => {
                                queue.push_ui(AsyncUiUpdate::InstancesChanged {
                                    select_id: Some(inst.id),
                                });
                                queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                                queue.push_ui(AsyncUiUpdate::Toast {
                                    kind: "success".to_string(),
                                    title: "Modpack instalado".to_string(),
                                    message: inst.name,
                                });
                            }
                            Err(e) => {
                                queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                                queue.push_ui(AsyncUiUpdate::Toast {
                                    kind: "error".to_string(),
                                    title: "Error instalando modpack".to_string(),
                                    message: e,
                                });
                            }
                        }
                    } else {
                        if inst_id.is_empty() {
                            queue.push_ui(AsyncUiUpdate::Toast {
                                kind: "warning".to_string(),
                                title: "Selecciona una estancia".to_string(),
                                message: "Debes tener una estancia activa para instalar este contenido.".to_string(),
                            });
                            return;
                        }
                        match ModrinthClient::install_mod_file(
                            &inst_id,
                            &file.url,
                            &file.filename,
                            Some(&ver.id),
                        )
                        .await
                        {
                            Ok(_) => {
                                queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                                queue.push_ui(AsyncUiUpdate::Toast {
                                    kind: "success".to_string(),
                                    title: "Contenido instalado".to_string(),
                                    message: format!("{} ({})", title, file.filename),
                                });
                            }
                            Err(e) => {
                                queue.push_ui(AsyncUiUpdate::Toast {
                                    kind: "error".to_string(),
                                    title: "Error instalando archivo".to_string(),
                                    message: e,
                                });
                            }
                        }
                    }
                });
            }
        });
    }

    pub fn fetch_mojang_versions(self: Pin<&mut Self>) {
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                if let Ok(manifest) = rt.block_on(VersionFetcher::fetch_mojang_manifest()) {
                    let json = serde_json::to_string(&manifest.versions)
                        .unwrap_or_else(|_| "[]".to_string());
                    queue.push_ui(AsyncUiUpdate::MojangVersions(json));
                }
            }
        });
    }

    pub fn fetch_horizon_status(self: Pin<&mut Self>) {
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                let status = rt.block_on(HorizonManager::fetch_status());
                let json = serde_json::to_string(&status).unwrap_or_else(|_| "null".to_string());
                queue.push_ui(AsyncUiUpdate::HorizonStatus(json));
            }
        });
    }

    pub fn prepare_horizon_runtime(
        mut self: Pin<&mut Self>,
        allow_java_install: bool,
        force_update: bool,
    ) {
        self.as_mut().set_is_preparing_horizon(true);
        let queue = self.rust().queue.clone();
        let sink: SharedEventSink = queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_multi_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                match rt.block_on(HorizonManager::prepare_runtime(
                    sink.as_ref(),
                    allow_java_install,
                    force_update,
                )) {
                    Ok(status) => {
                        let json =
                            serde_json::to_string(&status).unwrap_or_else(|_| "null".to_string());
                        queue.push_ui(AsyncUiUpdate::HorizonStatus(json));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: "Horizon Rust preparado".to_string(),
                            message: format!(
                                "Motor {} listo para Minecraft {}",
                                status.release_tag, status.target_mc_version
                            ),
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::PreparingHorizon(false));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error preparando Horizon".to_string(),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn detect_java(mut self: Pin<&mut Self>) {
        self.as_mut().set_is_scanning_java(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let list = JavaDetector::detect();
            let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
            queue.push_ui(AsyncUiUpdate::JavaRuntimes(json));
        });
    }

    pub fn fetch_java_releases(self: Pin<&mut Self>) {
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                if let Ok(rel) = rt.block_on(ghostty_core::java::adoptium::available_releases()) {
                    let json =
                        serde_json::to_string(&rel).unwrap_or_else(|_| "[8,17,21,25]".to_string());
                    queue.push_ui(AsyncUiUpdate::JavaReleases(json));
                }
            }
        });
    }

    pub fn download_java_runtime(
        mut self: Pin<&mut Self>,
        vendor: &QString,
        major_version: i32,
    ) {
        let v = vendor.to_string().to_ascii_lowercase();
        let maj = major_version.max(8) as u32;
        self.as_mut().set_is_downloading_java(true);
        let queue = self.rust().queue.clone();
        std::thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build();
            if let Ok(rt) = rt {
                let res = rt.block_on(async {
                    if v.contains("zulu") || v.contains("azul") {
                        ghostty_core::java::zulu::install(maj).await
                    } else {
                        ghostty_core::java::adoptium::install(maj).await
                    }
                });
                match res {
                    Ok(info) => {
                        let list = JavaDetector::detect();
                        let json =
                            serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                        queue.push_ui(AsyncUiUpdate::JavaRuntimes(json));
                        queue.push_ui(AsyncUiUpdate::DownloadingJava(false));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: format!("Java {maj} instalado"),
                            message: info.path,
                        });
                    }
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::DownloadingJava(false));
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: "Error descargando Java".to_string(),
                            message: e,
                        });
                    }
                }
            }
        });
    }

    pub fn save_global_settings(
        mut self: Pin<&mut Self>,
        min_ram_mb: i32,
        max_ram_mb: i32,
        java_path: &QString,
        jvm_args: &QString,
        concurrent_downloads: i32,
        discord_enabled: bool,
        discord_details: &QString,
        discord_state: &QString,
    ) {
        let mut cfg = LauncherManager::load_config().unwrap_or_default();
        cfg.min_ram_mb = min_ram_mb.max(512) as u64;
        cfg.max_ram_mb = max_ram_mb.max(1024) as u64;
        cfg.java_path = java_path.to_string().trim().to_string();
        cfg.custom_jvm_args = jvm_args.to_string();
        cfg.max_concurrent_downloads = concurrent_downloads.clamp(2, 32) as u32;
        cfg.enable_discord_rpc = discord_enabled;
        cfg.discord_Rpc_details = discord_details.to_string();
        cfg.discord_Rpc_state = discord_state.to_string();

        let _ = LauncherManager::save_config(&cfg);
        DiscordRpcManager::update_presence(
            cfg.enable_discord_rpc,
            &cfg.discord_Rpc_details,
            &cfg.discord_Rpc_state,
        );
        let cfg_json = serde_json::to_string(&cfg).unwrap_or_else(|_| "{}".to_string());
        self.as_mut().set_config_json(QString::from(&cfg_json));
        self.as_mut().show_toast(
            &QString::from("success"),
            &QString::from("Ajustes globales guardados"),
            &QString::from("Preferencias del sistema y Discord RPC sincronizadas."),
        );
    }

    pub fn save_theme_settings_json(mut self: Pin<&mut Self>, json_str: &QString) {
        let raw = json_str.to_string();
        if let Ok(parsed) = serde_json::from_str::<ThemeSettingsPayload>(&raw) {
            save_theme_settings(&parsed);
            let clean = serde_json::to_string(&parsed).unwrap_or(raw);
            self.as_mut().set_theme_settings_json(QString::from(&clean));
        }
    }

    pub fn show_toast(
        mut self: Pin<&mut Self>,
        kind: &QString,
        title: &QString,
        message: &QString,
    ) {
        self.as_mut().set_toast_type(kind.clone());
        self.as_mut().set_toast_title(title.clone());
        self.as_mut().set_toast_message(message.clone());
        let next = self.toast_seq().wrapping_add(1);
        self.as_mut().set_toast_seq(next);
    }

    pub fn trigger_burst(mut self: Pin<&mut Self>, kind: &QString) {
        self.as_mut().set_burst_kind(kind.clone());
        let next = self.burst_seq().wrapping_add(1);
        self.as_mut().set_burst_seq(next);
    }

    pub fn read_local_image_data_url(
        self: Pin<&mut Self>,
        file_url: &QString,
    ) -> QString {
        let path = clean_file_url(&file_url.to_string());
        if let Ok(bytes) = fs::read(&path) {
            let b64 = encode_base64(&bytes);
            return QString::from(&format!("data:image/png;base64,{b64}"));
        }
        QString::from("")
    }

    pub fn capture_dir(&self) -> QString {
        let val = std::env::var("GHOSTTY_CAPTURE_DIR").unwrap_or_default();
        QString::from(&val)
    }

    pub fn exit_app(&self, code: i32) {
        std::process::exit(code);
    }
}
