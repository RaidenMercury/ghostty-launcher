#![allow(clippy::too_many_arguments)]

use crate::bridge::{events, state, util};
use cxx_qt::CxxQtType;
use cxx_qt_lib::QString;
use events::AsyncUiUpdate;
use ghostty_core::events::CoreEvent;
use ghostty_core::java::disco::JavaBuildPackage;
use ghostty_core::models::Account;
use state::LauncherControllerRust;
use std::pin::Pin;
use util::tr_bi;

use crate::handlers::{
    accounts, content, discover, game, horizon, instances, java, logs, settings, shell,
};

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
        #[qproperty(QString, launching_instance_id)]
        #[qproperty(QString, playing_instance_id)]
        #[qproperty(QString, launch_status)]
        #[qproperty(i32, launch_progress)]
        #[qproperty(QString, last_log_line)]
        #[qproperty(QString, logs_json)]
        #[qproperty(bool, logs_modal_open)]
        #[qproperty(QString, crash_analysis_json)]
        #[qproperty(bool, is_analyzing_crash)]
        #[qproperty(QString, mods_json)]
        #[qproperty(QString, pinned_mods_json)]
        #[qproperty(QString, mod_updates_json)]
        #[qproperty(QString, mod_audit_json)]
        #[qproperty(bool, is_loading_mods)]
        #[qproperty(bool, is_checking_updates)]
        #[qproperty(bool, is_auditing_mods)]
        #[qproperty(QString, worlds_json)]
        #[qproperty(QString, screenshots_json)]
        #[qproperty(bool, is_exporting_world)]
        #[qproperty(bool, has_schematics_support)]
        #[qproperty(QString, schematics_json)]
        #[qproperty(QString, latest_update_json)]
        #[qproperty(QString, discover_hits_json)]
        #[qproperty(QString, discover_notice)]
        #[qproperty(i32, discover_total_hits)]
        #[qproperty(QString, discover_versions_json)]
        #[qproperty(bool, is_searching_discover)]
        #[qproperty(bool, is_loading_versions)]
        #[qproperty(QString, mojang_versions_json)]
        #[qproperty(QString, horizon_status_json)]
        #[qproperty(bool, is_preparing_horizon)]
        #[qproperty(QString, java_runtimes_json)]
        #[qproperty(QString, java_releases_json)]
        #[qproperty(QString, java_catalog_json)]
        #[qproperty(QString, java_builds_json)]
        #[qproperty(bool, is_scanning_java)]
        #[qproperty(bool, is_loading_java_catalog)]
        #[qproperty(bool, is_loading_java_builds)]
        #[qproperty(bool, is_downloading_java)]
        #[qproperty(QString, config_json)]
        #[qproperty(QString, theme_settings_json)]
        #[qproperty(i32, instances_revision)]
        #[qproperty(QString, last_created_instance_id)]
        #[qproperty(i32, toast_seq)]
        #[qproperty(QString, toast_type)]
        #[qproperty(QString, toast_title)]
        #[qproperty(QString, toast_message)]
        #[qproperty(i32, horizon_java_required_seq)]
        #[qproperty(i32, horizon_java_required_major)]
        #[qproperty(QString, horizon_java_required_instance_id)]
        #[qproperty(QString, horizon_java_required_message)]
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
        fn set_logs_modal_open_flush(self: Pin<&mut LauncherController>, open: bool);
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
        fn open_screenshots_folder(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn apply_fps_preset(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            preset_id: &QString,
        );
        #[qinvokable]
        fn toggle_creator_mode(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn export_modlist_markdown(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
        ) -> QString;
        #[qinvokable]
        fn load_instance_worlds(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn export_world_zip(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            world_folder: &QString,
        );
        #[qinvokable]
        fn launch_world(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            world_folder: &QString,
        );
        #[qinvokable]
        fn load_instance_screenshots(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn copy_screenshot_to_clipboard(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            filename: &QString,
        );
        #[qinvokable]
        fn delete_screenshot(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            filename: &QString,
        );
        #[qinvokable]
        fn refresh_schematics_support(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn load_instance_schematics(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn import_schematic(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            file_url: &QString,
        );
        #[qinvokable]
        fn delete_schematic(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            source_dir: &QString,
            filename: &QString,
        );
        #[qinvokable]
        fn open_schematics_folder(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn open_content_folder(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            kind: &QString,
        );
        #[qinvokable]
        fn save_curseforge_settings(
            self: Pin<&mut LauncherController>,
            proxy_url: &QString,
            api_key: &QString,
        );
        #[qinvokable]
        fn check_for_updates(self: Pin<&mut LauncherController>);
        #[qinvokable]
        fn import_dropped_files(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            urls_json: &QString,
            preferred_kind: &QString,
        );
        #[qinvokable]
        fn transfer_content_between_instances(
            self: Pin<&mut LauncherController>,
            src_id: &QString,
            dst_id: &QString,
            kind: &QString,
            item_name: &QString,
            move_item: bool,
        );
        #[qinvokable]
        fn instance_supports_schematics(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
        ) -> bool;
        #[qinvokable]
        fn open_launcher_folder(self: Pin<&mut LauncherController>);
        #[qinvokable]
        fn open_runtimes_folder(self: Pin<&mut LauncherController>);
        #[qinvokable]
        fn clear_launcher_cache(self: Pin<&mut LauncherController>);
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
        fn update_all_content(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            kind: &QString,
            updates_json: &QString,
        );
        #[qinvokable]
        fn audit_instance_mods(self: Pin<&mut LauncherController>, instance_id: &QString);
        #[qinvokable]
        fn install_mod_dependency(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            dep_mod_id: &QString,
        );
        #[qinvokable]
        fn install_missing_dependencies(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            deps_json: &QString,
        );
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
        fn prepare_horizon_for_instance(
            self: Pin<&mut LauncherController>,
            instance_id: &QString,
            allow_java_install: bool,
        );
        #[qinvokable]
        fn detect_java(self: Pin<&mut LauncherController>);
        #[qinvokable]
        fn fetch_java_releases(self: Pin<&mut LauncherController>);
        #[qinvokable]
        fn fetch_java_catalog(self: Pin<&mut LauncherController>);
        #[qinvokable]
        fn fetch_java_builds(
            self: Pin<&mut LauncherController>,
            vendor: &QString,
            major_version: i32,
            package_type: &QString,
            release_status: &QString,
        );
        #[qinvokable]
        fn install_java_build(self: Pin<&mut LauncherController>, build_json: &QString);
        #[qinvokable]
        fn download_java_runtime(
            self: Pin<&mut LauncherController>,
            vendor: &QString,
            major_version: i32,
        );
        #[qinvokable]
        fn list_directory_json(
            self: Pin<&mut LauncherController>,
            dir_path: &QString,
            extensions_csv: &QString,
        ) -> QString;
        #[qinvokable]
        fn default_picker_dir(self: Pin<&mut LauncherController>, kind: &QString) -> QString;
        #[qinvokable]
        fn save_global_settings(
            self: Pin<&mut LauncherController>,
            min_ram_mb: i32,
            max_ram_mb: i32,
            java_path: &QString,
            jvm_args: &QString,
            concurrent_downloads: i32,
            close_on_launch: &QString,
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
            self.as_mut()
                .set_active_account_skin(QString::from(acc.skin_url.as_deref().unwrap_or("")));
            self.as_mut().set_active_account_model(QString::from(
                acc.skin_model.as_deref().unwrap_or("classic"),
            ));
            if prev_id != acc.id {
                let id_q = QString::from(&acc.id);
                self.as_mut().load_account_skin_and_capes(&id_q);
            }
        } else {
            self.as_mut().set_active_account_id(QString::from(""));
            self.as_mut().set_active_account_name(QString::from(""));
            self.as_mut().set_active_account_type(QString::from(""));
            self.as_mut().set_active_account_uuid(QString::from(""));
            self.as_mut().set_active_account_skin(QString::from(""));
            self.as_mut()
                .set_active_account_model(QString::from("classic"));
            self.as_mut().set_capes_json(QString::from("[]"));
        }
    }

    fn apply_core_event(mut self: Pin<&mut Self>, ev: CoreEvent, logs_dirty: &mut bool) {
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
                let verb = tr_bi("Instalando", "Installing");
                self.as_mut().set_launch_status(QString::from(&format!(
                    "{verb} ({}/{}): {}",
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
                *logs_dirty = true;
            }
            CoreEvent::GameStarted { instance_id } => {
                if self.launching_instance_id().to_string() == instance_id {
                    self.as_mut().rust_mut().last_launched_instance_id = instance_id.clone();
                    self.as_mut().set_is_launching(false);
                    self.as_mut().set_launching_instance_id(QString::from(""));
                    self.as_mut()
                        .set_playing_instance_id(QString::from(&instance_id));
                    self.as_mut().set_launch_progress(100);
                    self.as_mut()
                        .set_launch_status(QString::from(tr_bi("En partida", "In game")));
                }
            }
            CoreEvent::GameExited => {
                let crashed_id = self.rust().last_launched_instance_id.clone();
                let crash_hint = !crashed_id.is_empty()
                    && self.rust().log_buffer.iter().any(|l| {
                        l.contains("UnsupportedClassVersionError")
                            || l.contains("OutOfMemoryError")
                            || l.contains("MixinApplyError")
                            || l.contains("ModResolutionException")
                            || l.contains("Process crashed")
                            || l.contains("Exception in thread")
                    });
                let live_snapshot = if crash_hint {
                    self.rust().log_buffer.clone()
                } else {
                    Vec::new()
                };
                self.as_mut().rust_mut().last_launched_instance_id.clear();
                self.as_mut().set_is_launching(false);
                self.as_mut().set_launching_instance_id(QString::from(""));
                self.as_mut().set_playing_instance_id(QString::from(""));
                self.as_mut().set_launch_progress(0);
                self.as_mut().set_launch_status(QString::from(tr_bi(
                    "Sesión finalizada",
                    "Session finished",
                )));
                if crash_hint {
                    let q = self.rust().queue.clone();
                    crate::bridge::util::shared_runtime().spawn_blocking(move || {
                        if let Ok(res) =
                            ghostty_core::diagnostics::analyze_instance_crash_with_live(
                                &crashed_id,
                                &live_snapshot,
                            )
                        {
                            if let Some(first) = res.diagnoses.first() {
                                q.push_ui(AsyncUiUpdate::Toast {
                                    kind: "warning".to_string(),
                                    title: tr_bi(
                                        "Posible crash detectado",
                                        "Possible crash detected",
                                    )
                                    .to_string(),
                                    message: format!("{} — {}", first.title, first.summary),
                                });
                            }
                        }
                    });
                }
            }
        }
    }

    fn apply_ui_update(mut self: Pin<&mut Self>, up: AsyncUiUpdate) {
        match up {
            AsyncUiUpdate::AccountsUpdated(accs) => self.as_mut().sync_accounts_list(accs),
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
            AsyncUiUpdate::AccountBusy(b) => self.as_mut().set_is_busy_account(b),
            AsyncUiUpdate::InstancesChanged { select_id } => {
                if self.launching_instance_id().to_string().is_empty() {
                    self.as_mut().set_is_launching(false);
                    self.as_mut().set_launch_progress(0);
                }
                if let Some(sid) = select_id {
                    self.as_mut()
                        .set_last_created_instance_id(QString::from(&sid));
                } else {
                    self.as_mut()
                        .set_last_created_instance_id(QString::from(""));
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
            AsyncUiUpdate::ModsLoading(b) => self.as_mut().set_is_loading_mods(b),
            AsyncUiUpdate::ModUpdatesLoaded(json) => {
                self.as_mut().set_mod_updates_json(QString::from(&json));
                self.as_mut().set_is_checking_updates(false);
            }
            AsyncUiUpdate::CheckingUpdates(b) => self.as_mut().set_is_checking_updates(b),
            AsyncUiUpdate::ModAuditLoaded(json) => {
                self.as_mut().set_mod_audit_json(QString::from(&json));
                self.as_mut().set_is_auditing_mods(false);
            }
            AsyncUiUpdate::AuditingMods(b) => self.as_mut().set_is_auditing_mods(b),
            AsyncUiUpdate::DiscoverHits {
                hits_json,
                total_hits,
            } => {
                self.as_mut()
                    .set_discover_hits_json(QString::from(&hits_json));
                self.as_mut().set_discover_total_hits(total_hits);
                self.as_mut().set_is_searching_discover(false);
            }
            AsyncUiUpdate::DiscoverNotice(n) => {
                self.as_mut().set_discover_notice(QString::from(&n));
            }
            AsyncUiUpdate::SearchingDiscover(b) => self.as_mut().set_is_searching_discover(b),
            AsyncUiUpdate::DiscoverVersions(json) => {
                self.as_mut()
                    .set_discover_versions_json(QString::from(&json));
                self.as_mut().set_is_loading_versions(false);
            }
            AsyncUiUpdate::LoadingVersions(b) => self.as_mut().set_is_loading_versions(b),
            AsyncUiUpdate::MojangVersions(json) => {
                self.as_mut().set_mojang_versions_json(QString::from(&json));
            }
            AsyncUiUpdate::HorizonStatus(json) => {
                self.as_mut().set_horizon_status_json(QString::from(&json));
                self.as_mut().set_is_preparing_horizon(false);
            }
            AsyncUiUpdate::PreparingHorizon(b) => self.as_mut().set_is_preparing_horizon(b),
            AsyncUiUpdate::JavaRuntimes(json) => {
                self.as_mut().set_java_runtimes_json(QString::from(&json));
                self.as_mut().set_is_scanning_java(false);
            }
            AsyncUiUpdate::ScanningJava(b) => self.as_mut().set_is_scanning_java(b),
            AsyncUiUpdate::JavaReleases(json) => {
                self.as_mut().set_java_releases_json(QString::from(&json));
            }
            AsyncUiUpdate::JavaCatalog(json) => {
                self.as_mut().set_java_catalog_json(QString::from(&json));
                self.as_mut().set_is_loading_java_catalog(false);
            }
            AsyncUiUpdate::LoadingJavaCatalog(b) => self.as_mut().set_is_loading_java_catalog(b),
            AsyncUiUpdate::JavaBuilds(json) => {
                self.as_mut().set_java_builds_json(QString::from(&json));
                self.as_mut().set_is_loading_java_builds(false);
            }
            AsyncUiUpdate::LoadingJavaBuilds(b) => self.as_mut().set_is_loading_java_builds(b),
            AsyncUiUpdate::DownloadingJava(b) => self.as_mut().set_is_downloading_java(b),
            AsyncUiUpdate::InstanceLogs(lines) => {
                self.as_mut().rust_mut().log_buffer = lines;
                let json = serde_json::to_string(&self.rust().log_buffer)
                    .unwrap_or_else(|_| "[]".to_string());
                self.as_mut().set_logs_json(QString::from(&json));
            }
            AsyncUiUpdate::CrashAnalysis(json) => {
                self.as_mut().set_crash_analysis_json(QString::from(&json));
                self.as_mut().set_is_analyzing_crash(false);
            }
            AsyncUiUpdate::AnalyzingCrash(b) => self.as_mut().set_is_analyzing_crash(b),
            AsyncUiUpdate::Toast {
                kind,
                title,
                message,
            } => {
                self.as_mut().show_toast(
                    &QString::from(&kind),
                    &QString::from(&title),
                    &QString::from(&message),
                );
            }
            AsyncUiUpdate::HorizonJavaRequired {
                instance_id,
                major,
                message,
            } => {
                self.as_mut()
                    .set_horizon_java_required_instance_id(QString::from(&instance_id));
                self.as_mut().set_horizon_java_required_major(major);
                self.as_mut()
                    .set_horizon_java_required_message(QString::from(&message));
                let next = self.horizon_java_required_seq().wrapping_add(1);
                self.as_mut().set_horizon_java_required_seq(next);
            }
            AsyncUiUpdate::HorizonReadyRelaunch(id) => {
                self.as_mut().launch_instance(&QString::from(&id));
            }
            AsyncUiUpdate::Burst(kind) => {
                self.as_mut().trigger_burst(&QString::from(&kind));
            }
            AsyncUiUpdate::WorldsLoaded { req_id, json } => {
                if req_id == self.rust().worlds_req_seq {
                    self.as_mut().set_worlds_json(QString::from(&json));
                }
            }
            AsyncUiUpdate::ExportingWorld(b) => {
                self.as_mut().set_is_exporting_world(b);
            }
            AsyncUiUpdate::ScreenshotsLoaded { req_id, json } => {
                if req_id == self.rust().shots_req_seq {
                    self.as_mut().set_screenshots_json(QString::from(&json));
                }
            }
            AsyncUiUpdate::SchematicsSupport(supported) => {
                self.as_mut().set_has_schematics_support(supported);
            }
            AsyncUiUpdate::SchematicsLoaded { req_id, json } => {
                if req_id == self.rust().schem_req_seq {
                    self.as_mut().set_schematics_json(QString::from(&json));
                }
            }
            AsyncUiUpdate::UpdateCheckReady(json) => {
                self.as_mut().set_latest_update_json(QString::from(&json));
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
        self.as_mut().fetch_java_releases();
        self.as_mut().fetch_java_catalog();
        self.as_mut().check_for_updates();
    }

    pub fn poll_events(mut self: Pin<&mut Self>) {
        let core_events = self.rust().queue.drain_core();
        let mut logs_dirty = false;
        for ev in core_events {
            self.as_mut().apply_core_event(ev, &mut logs_dirty);
        }
        if logs_dirty {
            if *self.logs_modal_open() {
                let json = serde_json::to_string(&self.rust().log_buffer)
                    .unwrap_or_else(|_| "[]".to_string());
                self.as_mut().set_logs_json(QString::from(&json));
                self.as_mut().rust_mut().logs_dirty_pending = false;
            } else {
                self.as_mut().rust_mut().logs_dirty_pending = true;
            }
        }
        for up in self.rust().queue.drain_ui() {
            self.as_mut().apply_ui_update(up);
        }
    }

    pub fn launch_instance(mut self: Pin<&mut Self>, instance_id: &QString) {
        if *self.is_launching()
            || !self.launching_instance_id().to_string().is_empty()
            || !self.playing_instance_id().to_string().is_empty()
        {
            return;
        }
        let target_id = instance_id.to_string();
        if target_id.is_empty() {
            return;
        }
        let Some(instance) = game::find_instance_by_id(&target_id) else {
            self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from("Instancia no encontrada"),
                &QString::from(&target_id),
            );
            return;
        };
        let starting = tr_bi("Iniciando", "Starting");
        let name = instance.name.clone();
        self.as_mut().rust_mut().log_buffer.clear();
        self.as_mut().set_logs_json(QString::from("[]"));
        self.as_mut().set_is_launching(true);
        self.as_mut()
            .set_launching_instance_id(QString::from(&target_id));
        self.as_mut().set_playing_instance_id(QString::from(""));
        self.as_mut().set_launch_progress(2);
        self.as_mut()
            .set_launch_status(QString::from(&format!("{starting} {name}...")));
        self.as_mut().trigger_burst(&QString::from("launch"));
        game::launch_instance_async(self.rust().queue.clone(), instance);
    }

    pub fn stop_instance(mut self: Pin<&mut Self>) {
        game::stop_running_game();
        self.as_mut().rust_mut().last_launched_instance_id.clear();
        self.as_mut().set_is_launching(false);
        self.as_mut().set_launching_instance_id(QString::from(""));
        self.as_mut().set_playing_instance_id(QString::from(""));
        self.as_mut().set_launch_progress(0);
        self.as_mut().set_launch_status(QString::from(tr_bi(
            "Instancia detenida",
            "Instance stopped",
        )));
    }

    pub fn clear_logs(mut self: Pin<&mut Self>) {
        self.as_mut().rust_mut().log_buffer.clear();
        self.as_mut().rust_mut().logs_dirty_pending = false;
        self.as_mut().set_logs_json(QString::from("[]"));
        self.as_mut().set_last_log_line(QString::from(""));
    }

    pub fn set_logs_modal_open_flush(mut self: Pin<&mut Self>, open: bool) {
        self.as_mut().set_logs_modal_open(open);
        if open && self.rust().logs_dirty_pending {
            let json =
                serde_json::to_string(&self.rust().log_buffer).unwrap_or_else(|_| "[]".to_string());
            self.as_mut().set_logs_json(QString::from(&json));
            self.as_mut().rust_mut().logs_dirty_pending = false;
        }
    }

    pub fn load_instance_logs(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        let active_playing = self.playing_instance_id().to_string();
        let active_launching = self.launching_instance_id().to_string();
        if (id == active_playing || id == active_launching) && !self.rust().log_buffer.is_empty() {
            let json =
                serde_json::to_string(&self.rust().log_buffer).unwrap_or_else(|_| "[]".to_string());
            self.as_mut().set_logs_json(QString::from(&json));
            return;
        }
        logs::load_instance_logs(self.rust().queue.clone(), id);
    }

    pub fn analyze_instance_crash(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_analyzing_crash(true);
        logs::analyze_instance_crash(
            self.rust().queue.clone(),
            id,
            self.rust().log_buffer.clone(),
        );
    }

    pub fn apply_crash_fix(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        action_kind: &QString,
        action_payload: &QString,
    ) {
        match logs::apply_crash_fix(
            &instance_id.to_string(),
            &action_kind.to_string(),
            &action_payload.to_string(),
        ) {
            logs::CrashFixOutcome::OpenModsTab => {
                self.as_mut().set_active_tab(QString::from("mods"));
            }
            logs::CrashFixOutcome::InstallJava(major) => {
                self.as_mut()
                    .download_java_runtime(&QString::from("temurin"), major);
            }
            logs::CrashFixOutcome::UpdatedInstance(payload) => {
                let rev = self.instances_revision().wrapping_add(1);
                self.as_mut().set_instances_revision(rev);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Corrección aplicada"),
                    &QString::from(&payload),
                );
            }
            logs::CrashFixOutcome::NoOp => {}
        }
    }

    #[allow(clippy::too_many_arguments)]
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
        match instances::CreateInstanceInput::from_raw(
            &name.to_string(),
            &mc_version.to_string(),
            &loader.to_string(),
            &icon.to_string(),
            max_ram_mb,
            &jvm_args.to_string(),
            &pre_launch.to_string(),
        ) {
            Ok(input) => instances::create_instance_async(self.rust().queue.clone(), input),
            Err((title, msg)) => self.as_mut().show_toast(
                &QString::from("warning"),
                &QString::from(&title),
                &QString::from(&msg),
            ),
        }
    }

    #[allow(clippy::too_many_arguments)]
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
        let Some(res) = instances::update_instance_fields(instances::UpdateInstanceInput {
            id: &id.to_string(),
            name: &name.to_string(),
            group_name: &group_name.to_string(),
            icon: &icon.to_string(),
            favorite,
            min_ram_mb,
            max_ram_mb,
            java_path: &java_path.to_string(),
            jvm_args: &jvm_args.to_string(),
            pre_launch: &pre_launch.to_string(),
            post_exit: &post_exit.to_string(),
            server_auto_connect: &server_auto_connect.to_string(),
            res_width,
            res_height,
            fullscreen,
        }) else {
            return;
        };
        match res {
            Ok(inst_name) => {
                let rev = self.instances_revision().wrapping_add(1);
                self.as_mut().set_instances_revision(rev);
                let msg = if util::is_en() {
                    format!("Configuration synchronized with \"{inst_name}\".")
                } else {
                    format!("Configuración sincronizada con \"{inst_name}\".")
                };
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from(tr_bi("Ajustes guardados", "Settings saved")),
                    &QString::from(&msg),
                );
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from(tr_bi("Error al guardar", "Save failed")),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn duplicate_instance_by_id(self: Pin<&mut Self>, id: &QString) {
        let target = id.to_string();
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn_blocking(move || {
            match instances::duplicate_instance_by_id(&target) {
                Ok(dup) => {
                    queue.push_ui(AsyncUiUpdate::InstancesChanged {
                        select_id: Some(dup.id),
                    });
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: tr_bi("Instancia duplicada", "Instance duplicated").to_string(),
                        message: dup.name,
                    });
                }
                Err(e) => queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al duplicar", "Failed to duplicate").to_string(),
                    message: e,
                }),
            }
        });
    }

    pub fn delete_instance_by_id(self: Pin<&mut Self>, id: &QString) {
        let target = id.to_string();
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn_blocking(move || {
            match instances::delete_instance_by_id(&target) {
                Ok(_) => {
                    queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "info".to_string(),
                        title: tr_bi("Instancia eliminada", "Instance deleted").to_string(),
                        message: tr_bi(
                            "Los archivos de la estancia fueron eliminados.",
                            "The instance files were removed.",
                        )
                        .to_string(),
                    });
                }
                Err(e) => queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al eliminar", "Delete failed").to_string(),
                    message: e,
                }),
            }
        });
    }

    pub fn export_instance_async(self: Pin<&mut Self>, instance_id: &QString, format: &QString) {
        instances::export_instance_async(
            self.rust().queue.clone(),
            instance_id.to_string(),
            format.to_string(),
        );
    }

    pub fn import_mrpack_async(self: Pin<&mut Self>, file_url: &QString, custom_name: &QString) {
        instances::import_mrpack_async(
            self.rust().queue.clone(),
            &file_url.to_string(),
            &custom_name.to_string(),
        );
    }

    pub fn open_instance_folder(self: Pin<&mut Self>, instance_id: &QString) {
        shell::open_instance_folder(&instance_id.to_string());
    }

    pub fn open_screenshots_folder(self: Pin<&mut Self>, instance_id: &QString) {
        if let Ok(dir) =
            ghostty_core::instances::InstanceManager::get_instance_dir(&instance_id.to_string())
        {
            let shots = dir.join("screenshots");
            let _ = std::fs::create_dir_all(&shots);
            crate::bridge::util::spawn_host_open(&shots.to_string_lossy());
        }
    }

    pub fn apply_fps_preset(mut self: Pin<&mut Self>, instance_id: &QString, preset_id: &QString) {
        if *self.is_launching() || !self.playing_instance_id().to_string().is_empty() {
            return;
        }
        let id = instance_id.to_string();
        let pid = preset_id.to_string();
        if id.is_empty() || pid.is_empty() {
            return;
        }
        let queue = self.rust().queue.clone();
        self.as_mut().set_is_launching(true);
        self.as_mut().set_launch_progress(5);
        self.as_mut().set_launch_status(QString::from(tr_bi(
            "Aplicando preset de optimización...",
            "Applying optimization preset...",
        )));
        crate::bridge::util::shared_runtime().spawn(async move {
            let sink: ghostty_core::events::SharedEventSink = queue.clone();
            match ghostty_core::presets::apply_fps_preset(sink.as_ref(), &id, &pid).await {
                Ok(files) => {
                    queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: tr_bi("Preset aplicado", "Preset applied").to_string(),
                        message: format!("{} mods instalados.", files.len()),
                    });
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: tr_bi("No se pudo aplicar preset", "Preset failed").to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn toggle_creator_mode(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if let Ok(mut instances) = ghostty_core::launcher::LauncherManager::load_instances() {
            if let Some(inst) = instances.iter_mut().find(|i| i.id == id) {
                inst.creator_mode = !inst.creator_mode;
                let enabled = inst.creator_mode;
                let updated = inst.clone();
                if ghostty_core::instances::InstanceManager::update_instance(updated).is_ok() {
                    let rev = self.instances_revision().wrapping_add(1);
                    self.as_mut().set_instances_revision(rev);
                    self.as_mut().show_toast(
                        &QString::from("info"),
                        &QString::from("Creator Mode"),
                        &QString::from(if enabled {
                            tr_bi(
                                "Activado: sin pausa al perder foco al lanzar.",
                                "Enabled: pause-on-lost-focus disabled on launch.",
                            )
                        } else {
                            tr_bi("Desactivado.", "Disabled.")
                        }),
                    );
                }
            }
        }
    }

    pub fn export_modlist_markdown(mut self: Pin<&mut Self>, instance_id: &QString) -> QString {
        let id = instance_id.to_string();
        if let Some(inst) = game::find_instance_by_id(&id) {
            if let Ok(md) = ghostty_core::presets::build_modlist_markdown(&inst) {
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from(tr_bi("Modlist lista", "Modlist ready")),
                    &QString::from(tr_bi(
                        "Lista Markdown generada.",
                        "Markdown modlist generated.",
                    )),
                );
                return QString::from(&md);
            }
        }
        QString::from("")
    }

    pub fn load_instance_worlds(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            self.as_mut().set_worlds_json(QString::from("[]"));
            return;
        }
        let next_seq = self.rust().worlds_req_seq.wrapping_add(1);
        self.as_mut().rust_mut().worlds_req_seq = next_seq;
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn(async move {
            let list = tokio::task::spawn_blocking(move || {
                ghostty_core::worlds::list_worlds(&id).unwrap_or_default()
            })
            .await
            .unwrap_or_default();
            let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
            queue.push_ui(AsyncUiUpdate::WorldsLoaded {
                req_id: next_seq,
                json,
            });
        });
    }

    pub fn export_world_zip(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        world_folder: &QString,
    ) {
        let id = instance_id.to_string();
        let world = world_folder.to_string();
        if id.is_empty() || world.is_empty() || *self.is_exporting_world() {
            return;
        }
        if self.playing_instance_id().to_string() == id
            || self.launching_instance_id().to_string() == id
        {
            self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from(tr_bi("Instancia en ejecución", "Instance running")),
                &QString::from(tr_bi(
                    "Cierra Minecraft antes de respaldar este mundo.",
                    "Close Minecraft before backing up this world.",
                )),
            );
            return;
        }
        self.as_mut().set_is_exporting_world(true);
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn(async move {
            let res = ghostty_core::worlds::export_world_zip(&id, &world).await;
            queue.push_ui(AsyncUiUpdate::ExportingWorld(false));
            match res {
                Ok(path) => {
                    let fname = path
                        .file_name()
                        .map(|n| n.to_string_lossy().to_string())
                        .unwrap_or_default();
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: tr_bi("Mundo exportado", "World exported").to_string(),
                        message: fname,
                    });
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: tr_bi("Error al exportar mundo", "World export failed").to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn launch_world(mut self: Pin<&mut Self>, instance_id: &QString, world_folder: &QString) {
        if *self.is_launching()
            || !self.launching_instance_id().to_string().is_empty()
            || !self.playing_instance_id().to_string().is_empty()
        {
            return;
        }
        let target_id = instance_id.to_string();
        let world = world_folder.to_string();
        if target_id.is_empty() || world.is_empty() {
            return;
        }
        let Some(instance) = game::find_instance_by_id(&target_id) else {
            return;
        };
        if !ghostty_core::worlds::supports_quick_play_singleplayer(&instance.mc_version) {
            self.as_mut().show_toast(
                &QString::from("info"),
                &QString::from(tr_bi(
                    "Quick Join requiere 1.20+",
                    "Quick Join requires 1.20+",
                )),
                &QString::from(tr_bi(
                    "Iniciando Minecraft normalmente...",
                    "Launching Minecraft normally...",
                )),
            );
            self.as_mut().launch_instance(instance_id);
            return;
        }
        let starting = tr_bi("Entrando a", "Joining");
        self.as_mut().rust_mut().log_buffer.clear();
        self.as_mut().set_logs_json(QString::from("[]"));
        self.as_mut().set_is_launching(true);
        self.as_mut()
            .set_launching_instance_id(QString::from(&target_id));
        self.as_mut().set_playing_instance_id(QString::from(""));
        self.as_mut().set_launch_progress(2);
        self.as_mut()
            .set_launch_status(QString::from(&format!("{starting} {world}...")));
        self.as_mut().trigger_burst(&QString::from("launch"));
        game::launch_instance_with_args_async(
            self.rust().queue.clone(),
            instance,
            vec!["--quickPlaySingleplayer".to_string(), world],
        );
    }

    pub fn load_instance_screenshots(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            self.as_mut().set_screenshots_json(QString::from("[]"));
            return;
        }
        let next_seq = self.rust().shots_req_seq.wrapping_add(1);
        self.as_mut().rust_mut().shots_req_seq = next_seq;
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn(async move {
            let list = tokio::task::spawn_blocking(move || {
                ghostty_core::worlds::list_screenshots(&id).unwrap_or_default()
            })
            .await
            .unwrap_or_default();
            let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
            queue.push_ui(AsyncUiUpdate::ScreenshotsLoaded {
                req_id: next_seq,
                json,
            });
        });
    }

    pub fn copy_screenshot_to_clipboard(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
    ) {
        let id = instance_id.to_string();
        let name = filename.to_string();
        if let Ok(list) = ghostty_core::worlds::list_screenshots(&id) {
            if let Some(shot) = list.into_iter().find(|s| s.filename == name) {
                if crate::clipboard::copy_image_to_clipboard(&shot.file_path) {
                    self.as_mut().show_toast(
                        &QString::from("success"),
                        &QString::from(tr_bi("Captura copiada", "Screenshot copied")),
                        &QString::from(&name),
                    );
                    return;
                }
            }
        }
        self.as_mut().show_toast(
            &QString::from("error"),
            &QString::from(tr_bi("No se pudo copiar", "Copy failed")),
            &QString::from(&name),
        );
    }

    pub fn delete_screenshot(mut self: Pin<&mut Self>, instance_id: &QString, filename: &QString) {
        let id = instance_id.to_string();
        let name = filename.to_string();
        match ghostty_core::worlds::delete_screenshot(&id, &name) {
            Ok(()) => {
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from(tr_bi("Captura eliminada", "Screenshot deleted")),
                    &QString::from(&name),
                );
                self.as_mut().load_instance_screenshots(instance_id);
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from(tr_bi("Error al eliminar", "Delete failed")),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn refresh_schematics_support(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            self.as_mut().set_has_schematics_support(false);
            return;
        }
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn(async move {
            let supported = tokio::task::spawn_blocking(move || {
                ghostty_core::worlds::has_schematics_support(&id)
            })
            .await
            .unwrap_or(false);
            queue.push_ui(AsyncUiUpdate::SchematicsSupport(supported));
        });
    }

    pub fn load_instance_schematics(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            self.as_mut().set_schematics_json(QString::from("[]"));
            return;
        }
        let next_seq = self.rust().schem_req_seq.wrapping_add(1);
        self.as_mut().rust_mut().schem_req_seq = next_seq;
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn(async move {
            let list = tokio::task::spawn_blocking(move || {
                ghostty_core::worlds::list_schematics(&id).unwrap_or_default()
            })
            .await
            .unwrap_or_default();
            let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
            queue.push_ui(AsyncUiUpdate::SchematicsLoaded {
                req_id: next_seq,
                json,
            });
        });
    }

    pub fn import_schematic(mut self: Pin<&mut Self>, instance_id: &QString, file_url: &QString) {
        let id = instance_id.to_string();
        let path = util::clean_file_url(&file_url.to_string());
        match ghostty_core::worlds::import_schematic(&id, &path) {
            Ok(fname) => {
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from(tr_bi("Schematic importado", "Schematic imported")),
                    &QString::from(&fname),
                );
                self.as_mut().set_has_schematics_support(true);
                self.as_mut().load_instance_schematics(instance_id);
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from(tr_bi(
                        "Error al importar schematic",
                        "Schematic import failed",
                    )),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn delete_schematic(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        source_dir: &QString,
        filename: &QString,
    ) {
        let id = instance_id.to_string();
        let src = source_dir.to_string();
        let name = filename.to_string();
        match ghostty_core::worlds::delete_schematic(&id, &src, &name) {
            Ok(()) => {
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from(tr_bi("Schematic eliminado", "Schematic deleted")),
                    &QString::from(&name),
                );
                self.as_mut().load_instance_schematics(instance_id);
                self.as_mut().refresh_schematics_support(instance_id);
            }
            Err(e) => {
                self.as_mut().show_toast(
                    &QString::from("error"),
                    &QString::from(tr_bi("Error al eliminar", "Delete failed")),
                    &QString::from(&e),
                );
            }
        }
    }

    pub fn open_schematics_folder(self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if let Ok(dir) = ghostty_core::instances::InstanceManager::get_instance_dir(&id) {
            let schem_dir = dir.join("schematics");
            let _ = std::fs::create_dir_all(&schem_dir);
            crate::bridge::util::spawn_host_open(&schem_dir.to_string_lossy());
        }
    }

    pub fn open_content_folder(self: Pin<&mut Self>, instance_id: &QString, kind: &QString) {
        let id = instance_id.to_string();
        let k = kind.to_string();
        if let Ok(dir) = ghostty_core::instances::InstanceManager::get_instance_dir(&id) {
            let sub = match k.as_str() {
                "resourcepacks" => "resourcepacks",
                "shaderpacks" => "shaderpacks",
                "worlds" => "saves",
                "screenshots" => "screenshots",
                "schematics" => "schematics",
                _ => "mods",
            };
            let target = dir.join(sub);
            let _ = std::fs::create_dir_all(&target);
            crate::bridge::util::spawn_host_open(&target.to_string_lossy());
        }
    }

    pub fn save_curseforge_settings(
        mut self: Pin<&mut Self>,
        proxy_url: &QString,
        api_key: &QString,
    ) {
        let mut cfg = ghostty_core::launcher::LauncherManager::load_config().unwrap_or_default();
        cfg.curseforge_proxy_url = proxy_url.to_string().trim().to_string();
        cfg.curseforge_api_key = api_key.to_string().trim().to_string();
        if let Err(e) = ghostty_core::launcher::LauncherManager::save_config(&cfg) {
            self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from(tr_bi(
                    "Error guardando CurseForge",
                    "CurseForge save failed",
                )),
                &QString::from(&e),
            );
            return;
        }
        let cfg_json = serde_json::to_string(&cfg).unwrap_or_else(|_| "{}".to_string());
        self.as_mut().set_config_json(QString::from(&cfg_json));
        self.as_mut().show_toast(
            &QString::from("success"),
            &QString::from(tr_bi("CurseForge actualizado", "CurseForge updated")),
            &QString::from(tr_bi(
                "Configuración de API/Proxy guardada.",
                "API/Proxy configuration saved.",
            )),
        );
    }

    pub fn check_for_updates(self: Pin<&mut Self>) {
        let queue = self.rust().queue.clone();
        util::shared_runtime().spawn(async move {
            if let Ok(info) = ghostty_core::updater::check_latest_release().await {
                let json = serde_json::to_string(&info).unwrap_or_else(|_| "null".to_string());
                queue.push_ui(AsyncUiUpdate::UpdateCheckReady(json));
                if info.available {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "info".to_string(),
                        title: tr_bi("Actualización disponible", "Update available").to_string(),
                        message: format!(
                            "GhosttyLauncher v{} -> v{}",
                            info.current_version, info.latest_version
                        ),
                    });
                }
            }
        });
    }

    pub fn instance_supports_schematics(self: Pin<&mut Self>, instance_id: &QString) -> bool {
        let id = instance_id.to_string();
        !id.is_empty() && ghostty_core::worlds::has_schematics_support(&id)
    }

    pub fn import_dropped_files(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        urls_json: &QString,
        preferred_kind: &QString,
    ) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        let raw_urls: Vec<String> =
            serde_json::from_str(&urls_json.to_string()).unwrap_or_default();
        if raw_urls.is_empty() {
            return;
        }
        let paths: Vec<std::path::PathBuf> =
            raw_urls.iter().map(|u| util::clean_file_url(u)).collect();
        let pref = preferred_kind.to_string();
        let worlds_seq = self.rust().worlds_req_seq.wrapping_add(1);
        let shots_seq = self.rust().shots_req_seq.wrapping_add(1);
        let schem_seq = self.rust().schem_req_seq.wrapping_add(1);
        self.as_mut().rust_mut().worlds_req_seq = worlds_seq;
        self.as_mut().rust_mut().shots_req_seq = shots_seq;
        self.as_mut().rust_mut().schem_req_seq = schem_seq;
        let queue = self.rust().queue.clone();

        util::shared_runtime().spawn(async move {
            match ghostty_core::worlds::import_dropped_paths(&id, paths, &pref).await {
                Ok(res) => {
                    let count = res.imported.len();
                    let skipped = res.skipped.len();
                    if count > 0 {
                        let kinds: Vec<String> =
                            res.imported.iter().map(|i| i.kind.clone()).collect();
                        if kinds
                            .iter()
                            .any(|k| k == "mods" || k == "resourcepacks" || k == "shaderpacks")
                        {
                            let reload_k = if kinds.contains(&pref) {
                                pref.as_str()
                            } else {
                                kinds
                                    .iter()
                                    .find(|k| {
                                        *k == "mods" || *k == "resourcepacks" || *k == "shaderpacks"
                                    })
                                    .map(|s| s.as_str())
                                    .unwrap_or("mods")
                            };
                            content::load_instance_mods(queue.clone(), id.clone(), reload_k);
                        }
                        if kinds.iter().any(|k| k == "worlds") {
                            let id_w = id.clone();
                            let list = tokio::task::spawn_blocking(move || {
                                ghostty_core::worlds::list_worlds(&id_w).unwrap_or_default()
                            })
                            .await
                            .unwrap_or_default();
                            let json =
                                serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                            queue.push_ui(AsyncUiUpdate::WorldsLoaded {
                                req_id: worlds_seq,
                                json,
                            });
                        }
                        if kinds.iter().any(|k| k == "screenshots") {
                            let id_s = id.clone();
                            let list = tokio::task::spawn_blocking(move || {
                                ghostty_core::worlds::list_screenshots(&id_s).unwrap_or_default()
                            })
                            .await
                            .unwrap_or_default();
                            let json =
                                serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                            queue.push_ui(AsyncUiUpdate::ScreenshotsLoaded {
                                req_id: shots_seq,
                                json,
                            });
                        }
                        if kinds.iter().any(|k| k == "schematics") {
                            let id_sc = id.clone();
                            let list = tokio::task::spawn_blocking(move || {
                                ghostty_core::worlds::list_schematics(&id_sc).unwrap_or_default()
                            })
                            .await
                            .unwrap_or_default();
                            let json =
                                serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                            queue.push_ui(AsyncUiUpdate::SchematicsSupport(true));
                            queue.push_ui(AsyncUiUpdate::SchematicsLoaded {
                                req_id: schem_seq,
                                json,
                            });
                        }
                        let msg = if skipped > 0 {
                            format!("{count} importado(s), {skipped} omitido(s).")
                        } else {
                            format!("{count} archivo(s) detectado(s) e importado(s).")
                        };
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "success".to_string(),
                            title: tr_bi("Importación inteligente", "Smart import").to_string(),
                            message: msg,
                        });
                    } else if let Some(first_skip) = res.skipped.first() {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "info".to_string(),
                            title: tr_bi("Sin archivos importados", "Nothing imported").to_string(),
                            message: format!("{}: {}", first_skip.name, first_skip.kind),
                        });
                    }
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: tr_bi("Error al importar", "Import failed").to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn transfer_content_between_instances(
        mut self: Pin<&mut Self>,
        src_id: &QString,
        dst_id: &QString,
        kind: &QString,
        item_name: &QString,
        move_item: bool,
    ) {
        let s_id = src_id.to_string();
        let d_id = dst_id.to_string();
        let k = kind.to_string();
        let item = item_name.to_string();
        if s_id.is_empty() || d_id.is_empty() || item.is_empty() {
            return;
        }
        let playing = self.playing_instance_id().to_string();
        if playing == s_id || playing == d_id {
            self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from(tr_bi("Instancia en ejecución", "Instance running")),
                &QString::from(tr_bi(
                    "Cierra Minecraft antes de transferir archivos entre instancias.",
                    "Close Minecraft before transferring files between instances.",
                )),
            );
            return;
        }
        let worlds_seq = self.rust().worlds_req_seq.wrapping_add(1);
        let schem_seq = self.rust().schem_req_seq.wrapping_add(1);
        self.as_mut().rust_mut().worlds_req_seq = worlds_seq;
        self.as_mut().rust_mut().schem_req_seq = schem_seq;
        let queue = self.rust().queue.clone();

        util::shared_runtime().spawn(async move {
            match ghostty_core::worlds::transfer_content(&s_id, &d_id, &k, &item, move_item).await {
                Ok(dest_name) => {
                    if move_item {
                        if k == "worlds" {
                            let sid = s_id.clone();
                            let list = tokio::task::spawn_blocking(move || {
                                ghostty_core::worlds::list_worlds(&sid).unwrap_or_default()
                            })
                            .await
                            .unwrap_or_default();
                            let json =
                                serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                            queue.push_ui(AsyncUiUpdate::WorldsLoaded {
                                req_id: worlds_seq,
                                json,
                            });
                        } else if k == "schematics" {
                            let sid = s_id.clone();
                            let list = tokio::task::spawn_blocking(move || {
                                ghostty_core::worlds::list_schematics(&sid).unwrap_or_default()
                            })
                            .await
                            .unwrap_or_default();
                            let json =
                                serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                            queue.push_ui(AsyncUiUpdate::SchematicsLoaded {
                                req_id: schem_seq,
                                json,
                            });
                        } else {
                            content::load_instance_mods(queue.clone(), s_id.clone(), &k);
                        }
                    }
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: if move_item {
                            tr_bi("Movido a instancia", "Moved to instance").to_string()
                        } else {
                            tr_bi("Copiado a instancia", "Copied to instance").to_string()
                        },
                        message: dest_name,
                    });
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: tr_bi("Error al transferir", "Transfer failed").to_string(),
                        message: e,
                    });
                }
            }
        });
    }

    pub fn open_launcher_folder(self: Pin<&mut Self>) {
        shell::open_launcher_folder();
    }

    pub fn open_runtimes_folder(self: Pin<&mut Self>) {
        shell::open_runtimes_folder();
    }

    pub fn clear_launcher_cache(mut self: Pin<&mut Self>) {
        if let Some((kind, title, msg)) = shell::clear_launcher_cache() {
            self.as_mut().show_toast(
                &QString::from(&kind),
                &QString::from(&title),
                &QString::from(&msg),
            );
        }
    }

    pub fn open_external_url(self: Pin<&mut Self>, url: &QString) {
        shell::open_external_url(&url.to_string());
    }

    pub fn add_offline_account(mut self: Pin<&mut Self>, username: &QString) {
        let name = username.to_string();
        let Some(res) = accounts::add_offline_account(&name) else {
            return;
        };
        match res {
            Ok(accs) => {
                self.as_mut().sync_accounts_list(accs);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Cuenta Offline creada"),
                    &QString::from(name.trim()),
                );
            }
            Err(e) => self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from("Error creando cuenta"),
                &QString::from(&e),
            ),
        }
    }

    pub fn set_active_account(mut self: Pin<&mut Self>, account_id: &QString) {
        if let Ok(accs) = accounts::set_active_account(&account_id.to_string()) {
            self.as_mut().sync_accounts_list(accs);
        }
    }

    pub fn remove_account(mut self: Pin<&mut Self>, account_id: &QString) {
        if let Ok(accs) = accounts::remove_account(&account_id.to_string()) {
            self.as_mut().sync_accounts_list(accs);
        }
    }

    pub fn start_microsoft_oauth(mut self: Pin<&mut Self>) {
        if *self.is_busy_account() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        accounts::start_microsoft_oauth(self.rust().queue.clone());
    }

    pub fn cancel_microsoft_oauth(mut self: Pin<&mut Self>) {
        self.rust().queue.set_oauth_cancelled(true);
        self.as_mut().set_device_code_json(QString::from(""));
        self.as_mut().set_is_busy_account(false);
    }

    pub fn login_microsoft_direct(mut self: Pin<&mut Self>, identifier: &QString) {
        let ident = identifier.to_string().trim().to_string();
        if ident.is_empty() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        accounts::login_microsoft_direct(self.rust().queue.clone(), ident);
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
            if s.is_empty() {
                None
            } else {
                Some(s)
            }
        };
        if u.is_empty() || p.is_empty() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        accounts::login_elyby(self.rust().queue.clone(), u, p, t);
    }

    pub fn refresh_account_session(mut self: Pin<&mut Self>, account_id: &QString) {
        let id = account_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_busy_account(true);
        accounts::refresh_account_session(self.rust().queue.clone(), id);
    }

    pub fn load_account_skin_and_capes(self: Pin<&mut Self>, account_id: &QString) {
        let id = account_id.to_string();
        if id.is_empty() {
            return;
        }
        accounts::load_account_skin_and_capes(self.rust().queue.clone(), id);
    }

    pub fn update_account_skin(
        mut self: Pin<&mut Self>,
        account_id: &QString,
        skin_input: &QString,
        skin_model: &QString,
    ) {
        let id = account_id.to_string();
        if let Ok(accs) =
            accounts::update_account_skin(&id, &skin_input.to_string(), &skin_model.to_string())
        {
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

    pub fn set_account_cape(self: Pin<&mut Self>, account_id: &QString, cape_id: &QString) {
        let cid = {
            let s = cape_id.to_string().trim().to_string();
            if s.is_empty() {
                None
            } else {
                Some(s)
            }
        };
        accounts::set_account_cape(self.rust().queue.clone(), account_id.to_string(), cid);
    }

    pub fn load_instance_mods(mut self: Pin<&mut Self>, instance_id: &QString, kind: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_loading_mods(true);
        content::load_instance_mods(self.rust().queue.clone(), id, &kind.to_string());
    }

    pub fn toggle_instance_mod(
        self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
        kind: &QString,
    ) {
        if content::toggle_instance_mod(
            &instance_id.to_string(),
            &filename.to_string(),
            &kind.to_string(),
        ) {
            self.load_instance_mods(instance_id, kind);
        }
    }

    pub fn delete_instance_mod(
        self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
        kind: &QString,
    ) {
        if content::delete_instance_mod(
            &instance_id.to_string(),
            &filename.to_string(),
            &kind.to_string(),
        ) {
            self.load_instance_mods(instance_id, kind);
        }
    }

    pub fn toggle_mod_pin(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        filename: &QString,
        kind: &QString,
    ) {
        if let Some(json) = content::toggle_mod_pin(
            &instance_id.to_string(),
            &filename.to_string(),
            &kind.to_string(),
        ) {
            self.as_mut().set_pinned_mods_json(QString::from(&json));
        }
    }

    pub fn import_local_mods(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        file_url: &QString,
        kind: &QString,
    ) {
        match content::import_local_mods(&instance_id.to_string(), &file_url.to_string()) {
            Ok(count) => {
                self.as_mut().load_instance_mods(instance_id, kind);
                self.as_mut().show_toast(
                    &QString::from("success"),
                    &QString::from("Archivo importado"),
                    &QString::from(&format!("{count} elemento(s) añadidos.")),
                );
            }
            Err(e) => self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from("Error importando archivo"),
                &QString::from(&e),
            ),
        }
    }

    pub fn check_content_updates(mut self: Pin<&mut Self>, instance_id: &QString, kind: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_checking_updates(true);
        content::check_content_updates(self.rust().queue.clone(), id, kind.to_string());
    }

    pub fn update_single_content(
        self: Pin<&mut Self>,
        instance_id: &QString,
        kind: &QString,
        filename: &QString,
        target_version_id: &QString,
    ) {
        content::update_single_content(
            self.rust().queue.clone(),
            instance_id.to_string(),
            kind.to_string(),
            filename.to_string(),
            target_version_id.to_string(),
        );
    }

    pub fn update_all_content(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        kind: &QString,
        updates_json: &QString,
    ) {
        if content::update_all_content(
            self.rust().queue.clone(),
            instance_id.to_string(),
            kind.to_string(),
            &updates_json.to_string(),
        ) {
            self.as_mut().set_is_checking_updates(true);
        }
    }

    pub fn audit_instance_mods(mut self: Pin<&mut Self>, instance_id: &QString) {
        let id = instance_id.to_string();
        if id.is_empty() {
            return;
        }
        self.as_mut().set_is_auditing_mods(true);
        content::audit_instance_mods(self.rust().queue.clone(), id);
    }

    pub fn install_mod_dependency(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        dep_mod_id: &QString,
    ) {
        if content::install_missing_dependencies(
            self.rust().queue.clone(),
            instance_id.to_string(),
            vec![dep_mod_id.to_string()],
        ) {
            self.as_mut().set_is_auditing_mods(true);
        }
    }

    pub fn install_missing_dependencies(
        mut self: Pin<&mut Self>,
        instance_id: &QString,
        deps_json: &QString,
    ) {
        let deps: Vec<String> = serde_json::from_str(&deps_json.to_string()).unwrap_or_default();
        if content::install_missing_dependencies(
            self.rust().queue.clone(),
            instance_id.to_string(),
            deps,
        ) {
            self.as_mut().set_is_auditing_mods(true);
        }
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
        let params = discover::build_search_params(
            &provider.to_string(),
            &query.to_string(),
            &loader.to_string(),
            &mc_version.to_string(),
            &project_type.to_string(),
            &sort_by.to_string(),
        );
        match discover::search_discover(self.rust().queue.clone(), params) {
            Ok(()) => {
                self.as_mut().set_discover_notice(QString::from(""));
                self.as_mut().set_is_searching_discover(true);
            }
            Err(notice) => {
                self.as_mut().set_discover_notice(QString::from(notice));
                self.as_mut().set_discover_hits_json(QString::from("[]"));
                self.as_mut().set_discover_total_hits(0);
                self.as_mut().set_is_searching_discover(false);
            }
        }
    }

    pub fn load_project_versions(
        mut self: Pin<&mut Self>,
        project_id: &QString,
        loader: &QString,
        mc_version: &QString,
    ) {
        self.as_mut().set_is_loading_versions(true);
        discover::load_project_versions(
            self.rust().queue.clone(),
            project_id.to_string(),
            &loader.to_string(),
            &mc_version.to_string(),
        );
    }

    #[allow(clippy::too_many_arguments)]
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
        discover::install_discover_item(
            self.rust().queue.clone(),
            instance_id.to_string(),
            project_id.to_string(),
            project_title.to_string(),
            project_type.to_string(),
            &icon_url.to_string(),
            &loader.to_string(),
            &mc_version.to_string(),
            version_id.to_string(),
        );
    }

    pub fn fetch_mojang_versions(self: Pin<&mut Self>) {
        discover::fetch_mojang_versions(self.rust().queue.clone());
    }

    pub fn fetch_horizon_status(self: Pin<&mut Self>) {
        horizon::fetch_horizon_status(self.rust().queue.clone());
    }

    fn start_horizon_prepare(
        mut self: Pin<&mut Self>,
        allow_java_install: bool,
        force_update: bool,
        relaunch_instance_id: Option<String>,
    ) {
        if *self.is_preparing_horizon() {
            return;
        }
        self.as_mut().set_is_preparing_horizon(true);
        self.as_mut().set_launch_progress(3);
        self.as_mut()
            .set_launch_status(QString::from(if allow_java_install {
                tr_bi(
                    "Preparando Horizon Rust e instalando Java JDK requerido...",
                    "Preparing Horizon Rust & installing required Java JDK...",
                )
            } else {
                tr_bi(
                    "Preparando runtime Horizon Rust...",
                    "Preparing Horizon Rust runtime...",
                )
            }));
        horizon::prepare_horizon(
            self.rust().queue.clone(),
            allow_java_install,
            force_update,
            relaunch_instance_id,
        );
    }

    pub fn prepare_horizon_runtime(
        self: Pin<&mut Self>,
        allow_java_install: bool,
        force_update: bool,
    ) {
        self.start_horizon_prepare(allow_java_install, force_update, None);
    }

    pub fn prepare_horizon_for_instance(
        self: Pin<&mut Self>,
        instance_id: &QString,
        allow_java_install: bool,
    ) {
        let id = instance_id.to_string().trim().to_string();
        let target = if id.is_empty() { None } else { Some(id) };
        self.start_horizon_prepare(allow_java_install, false, target);
    }

    pub fn detect_java(mut self: Pin<&mut Self>) {
        self.as_mut().set_is_scanning_java(true);
        java::detect_java(self.rust().queue.clone());
    }

    pub fn fetch_java_releases(self: Pin<&mut Self>) {
        java::fetch_java_releases(self.rust().queue.clone());
    }

    pub fn fetch_java_catalog(mut self: Pin<&mut Self>) {
        self.as_mut().set_is_loading_java_catalog(true);
        java::fetch_java_catalog(self.rust().queue.clone());
    }

    pub fn fetch_java_builds(
        mut self: Pin<&mut Self>,
        vendor: &QString,
        major_version: i32,
        package_type: &QString,
        release_status: &QString,
    ) {
        self.as_mut().set_is_loading_java_builds(true);
        java::fetch_java_builds(
            self.rust().queue.clone(),
            vendor.to_string(),
            major_version,
            package_type.to_string(),
            release_status.to_string(),
        );
    }

    pub fn install_java_build(mut self: Pin<&mut Self>, build_json: &QString) {
        if *self.is_downloading_java() {
            return;
        }
        let Ok(pkg) = serde_json::from_str::<JavaBuildPackage>(&build_json.to_string()) else {
            self.as_mut().show_toast(
                &QString::from("error"),
                &QString::from("Paquete Java inválido"),
                &QString::from("No se pudo interpretar el build seleccionado."),
            );
            return;
        };
        let label = format!(
            "{} {} ({})",
            pkg.distribution_label,
            pkg.java_version,
            pkg.package_type.to_uppercase()
        );
        self.as_mut().set_is_downloading_java(true);
        self.as_mut().set_launch_progress(15);
        self.as_mut().set_launch_status(QString::from(&format!(
            "{} {label}...",
            tr_bi("Instalando", "Installing")
        )));
        java::install_java_build(self.rust().queue.clone(), pkg, label);
    }

    pub fn download_java_runtime(mut self: Pin<&mut Self>, vendor: &QString, major_version: i32) {
        if *self.is_downloading_java() {
            return;
        }
        let maj = major_version.max(8) as u32;
        self.as_mut().set_is_downloading_java(true);
        self.as_mut().set_launch_progress(15);
        self.as_mut().set_launch_status(QString::from(&format!(
            "{} {maj}...",
            tr_bi("Descargando Java JDK", "Downloading Java JDK")
        )));
        java::download_java_runtime(self.rust().queue.clone(), vendor.to_string(), major_version);
    }

    pub fn default_picker_dir(self: Pin<&mut Self>, kind: &QString) -> QString {
        QString::from(&shell::default_picker_dir(&kind.to_string()))
    }

    pub fn list_directory_json(
        self: Pin<&mut Self>,
        dir_path: &QString,
        extensions_csv: &QString,
    ) -> QString {
        QString::from(&shell::list_directory_json(
            &dir_path.to_string(),
            &extensions_csv.to_string(),
        ))
    }

    #[allow(clippy::too_many_arguments)]
    pub fn save_global_settings(
        mut self: Pin<&mut Self>,
        min_ram_mb: i32,
        max_ram_mb: i32,
        java_path: &QString,
        jvm_args: &QString,
        concurrent_downloads: i32,
        close_on_launch: &QString,
        discord_enabled: bool,
        discord_details: &QString,
        discord_state: &QString,
    ) {
        let (cfg_json, kind, title, msg) =
            settings::save_global_settings(settings::GlobalSettingsInput {
                min_ram_mb,
                max_ram_mb,
                java_path: &java_path.to_string(),
                jvm_args: &jvm_args.to_string(),
                concurrent_downloads,
                close_on_launch: &close_on_launch.to_string(),
                discord_enabled,
                discord_details: &discord_details.to_string(),
                discord_state: &discord_state.to_string(),
            });
        self.as_mut().set_config_json(QString::from(&cfg_json));
        self.as_mut().show_toast(
            &QString::from(&kind),
            &QString::from(&title),
            &QString::from(&msg),
        );
    }

    pub fn save_theme_settings_json(mut self: Pin<&mut Self>, json_str: &QString) {
        if let Some(clean) = settings::parse_and_save_theme_settings(&json_str.to_string()) {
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

    pub fn read_local_image_data_url(self: Pin<&mut Self>, file_url: &QString) -> QString {
        QString::from(&shell::read_local_image_data_url(&file_url.to_string()))
    }

    pub fn capture_dir(&self) -> QString {
        QString::from(&shell::capture_dir())
    }

    pub fn exit_app(&self, code: i32) {
        std::process::exit(code);
    }
}
