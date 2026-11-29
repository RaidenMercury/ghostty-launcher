use crate::bridge::events::QtEventQueue;
use crate::bridge::util::{is_english_locale, load_theme_settings, set_lang_en};
use cxx_qt_lib::QString;
use ghostty_core::accounts::AccountManager;
use ghostty_core::launcher::LauncherManager;
use std::sync::Arc;

pub struct LauncherControllerRust {
    pub(crate) active_tab: QString,
    pub(crate) active_account_id: QString,
    pub(crate) active_account_name: QString,
    pub(crate) active_account_type: QString,
    pub(crate) active_account_uuid: QString,
    pub(crate) active_account_skin: QString,
    pub(crate) active_account_model: QString,
    pub(crate) accounts_json: QString,
    pub(crate) capes_json: QString,
    pub(crate) device_code_json: QString,
    pub(crate) is_busy_account: bool,
    pub(crate) is_launching: bool,
    pub(crate) launching_instance_id: QString,
    pub(crate) playing_instance_id: QString,
    pub(crate) launch_status: QString,
    pub(crate) launch_progress: i32,
    pub(crate) last_log_line: QString,
    pub(crate) logs_json: QString,
    pub(crate) logs_modal_open: bool,
    pub(crate) crash_analysis_json: QString,
    pub(crate) is_analyzing_crash: bool,
    pub(crate) mods_json: QString,
    pub(crate) pinned_mods_json: QString,
    pub(crate) mod_updates_json: QString,
    pub(crate) mod_audit_json: QString,
    pub(crate) is_loading_mods: bool,
    pub(crate) is_checking_updates: bool,
    pub(crate) is_auditing_mods: bool,
    pub(crate) worlds_json: QString,
    pub(crate) screenshots_json: QString,
    pub(crate) is_exporting_world: bool,
    pub(crate) has_schematics_support: bool,
    pub(crate) schematics_json: QString,
    pub(crate) latest_update_json: QString,
    pub(crate) worlds_req_seq: u64,
    pub(crate) shots_req_seq: u64,
    pub(crate) schem_req_seq: u64,
    pub(crate) discover_hits_json: QString,
    pub(crate) discover_notice: QString,
    pub(crate) discover_total_hits: i32,
    pub(crate) discover_versions_json: QString,
    pub(crate) is_searching_discover: bool,
    pub(crate) is_loading_versions: bool,
    pub(crate) mojang_versions_json: QString,
    pub(crate) horizon_status_json: QString,
    pub(crate) is_preparing_horizon: bool,
    pub(crate) java_runtimes_json: QString,
    pub(crate) java_releases_json: QString,
    pub(crate) java_catalog_json: QString,
    pub(crate) java_builds_json: QString,
    pub(crate) is_scanning_java: bool,
    pub(crate) is_loading_java_catalog: bool,
    pub(crate) is_loading_java_builds: bool,
    pub(crate) is_downloading_java: bool,
    pub(crate) config_json: QString,
    pub(crate) theme_settings_json: QString,
    pub(crate) instances_revision: i32,
    pub(crate) last_created_instance_id: QString,
    pub(crate) toast_seq: i32,
    pub(crate) toast_type: QString,
    pub(crate) toast_title: QString,
    pub(crate) toast_message: QString,
    pub(crate) horizon_java_required_seq: i32,
    pub(crate) horizon_java_required_major: i32,
    pub(crate) horizon_java_required_instance_id: QString,
    pub(crate) horizon_java_required_message: QString,
    pub(crate) burst_seq: i32,
    pub(crate) burst_kind: QString,
    pub(crate) log_buffer: Vec<String>,
    pub(crate) logs_dirty_pending: bool,
    pub(crate) last_launched_instance_id: String,
    pub(crate) queue: Arc<QtEventQueue>,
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
        set_lang_en(is_english_locale(&theme.language));
        let theme_json = serde_json::to_string(&theme).unwrap_or_else(|_| "{}".to_string());

        Self {
            active_tab: QString::from("instances"),
            active_account_id: QString::from(active.as_ref().map(|a| a.id.as_str()).unwrap_or("")),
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
            launching_instance_id: QString::from(""),
            playing_instance_id: QString::from(""),
            launch_status: QString::from("Listo para jugar"),
            launch_progress: 0,
            last_log_line: QString::from(""),
            logs_json: QString::from("[]"),
            logs_modal_open: false,
            crash_analysis_json: QString::from("null"),
            is_analyzing_crash: false,
            mods_json: QString::from("[]"),
            pinned_mods_json: QString::from("[]"),
            mod_updates_json: QString::from("null"),
            mod_audit_json: QString::from("null"),
            is_loading_mods: false,
            is_checking_updates: false,
            is_auditing_mods: false,
            worlds_json: QString::from("[]"),
            screenshots_json: QString::from("[]"),
            is_exporting_world: false,
            has_schematics_support: false,
            schematics_json: QString::from("[]"),
            latest_update_json: QString::from("null"),
            worlds_req_seq: 0,
            shots_req_seq: 0,
            schem_req_seq: 0,
            discover_hits_json: QString::from("[]"),
            discover_notice: QString::from(""),
            discover_total_hits: 0,
            discover_versions_json: QString::from("[]"),
            is_searching_discover: false,
            is_loading_versions: false,
            mojang_versions_json: QString::from("[]"),
            horizon_status_json: QString::from("null"),
            is_preparing_horizon: false,
            java_runtimes_json: QString::from("[]"),
            java_releases_json: QString::from("[8,11,17,21,24,25,26,27]"),
            java_catalog_json: QString::from("null"),
            java_builds_json: QString::from("[]"),
            is_scanning_java: false,
            is_loading_java_catalog: false,
            is_loading_java_builds: false,
            is_downloading_java: false,
            config_json: QString::from(&cfg_json),
            theme_settings_json: QString::from(&theme_json),
            instances_revision: 0,
            last_created_instance_id: QString::from(""),
            toast_seq: 0,
            toast_type: QString::from("info"),
            toast_title: QString::from(""),
            toast_message: QString::from(""),
            horizon_java_required_seq: 0,
            horizon_java_required_major: 25,
            horizon_java_required_instance_id: QString::from(""),
            horizon_java_required_message: QString::from(""),
            burst_seq: 0,
            burst_kind: QString::from("preview"),
            log_buffer: Vec::new(),
            logs_dirty_pending: false,
            last_launched_instance_id: String::new(),
            queue: Arc::new(QtEventQueue::new()),
        }
    }
}
