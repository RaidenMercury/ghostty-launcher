use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{is_en, shared_runtime, tr_bi};
use ghostty_core::events::SharedEventSink;
use ghostty_core::horizon::HorizonManager;
use ghostty_core::java::JavaDetector;
use std::sync::Arc;

pub fn fetch_horizon_status(queue: Arc<QtEventQueue>) {
    shared_runtime().spawn(async move {
        let status = HorizonManager::fetch_status().await;
        let json = serde_json::to_string(&status).unwrap_or_else(|_| "null".to_string());
        queue.push_ui(AsyncUiUpdate::HorizonStatus(json));
    });
}

pub fn prepare_horizon(
    queue: Arc<QtEventQueue>,
    allow_java_install: bool,
    force_update: bool,
    relaunch_instance_id: Option<String>,
) {
    let sink: SharedEventSink = queue.clone();
    shared_runtime().spawn(async move {
        match HorizonManager::prepare_runtime(sink.as_ref(), allow_java_install, force_update).await
        {
            Ok(status) => {
                let list = JavaDetector::detect();
                let java_json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                queue.push_ui(AsyncUiUpdate::JavaRuntimes(java_json));

                let json = serde_json::to_string(&status).unwrap_or_else(|_| "null".to_string());
                queue.push_ui(AsyncUiUpdate::HorizonStatus(json));

                if let Some(inst_id) = relaunch_instance_id.filter(|s| !s.is_empty()) {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: tr_bi("Horizon y JDK listos", "Horizon & JDK ready").to_string(),
                        message: if is_en() {
                            format!("Starting Minecraft {}...", status.target_mc_version)
                        } else {
                            format!("Iniciando Minecraft {}...", status.target_mc_version)
                        },
                    });
                    queue.push_ui(AsyncUiUpdate::HorizonReadyRelaunch(inst_id));
                } else {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: tr_bi("Horizon Rust preparado", "Horizon Rust ready").to_string(),
                        message: if is_en() {
                            format!(
                                "Engine {} ready for Minecraft {}",
                                status.release_tag, status.target_mc_version
                            )
                        } else {
                            format!(
                                "Motor {} listo para Minecraft {}",
                                status.release_tag, status.target_mc_version
                            )
                        },
                    });
                }
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::PreparingHorizon(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error preparando Horizon", "Failed preparing Horizon")
                        .to_string(),
                    message: e,
                });
            }
        }
    });
}
