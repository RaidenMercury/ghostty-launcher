use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{shared_runtime, tr_bi};
use ghostty_core::engine::GameEngine;
use ghostty_core::events::{CoreEvent, SharedEventSink};
use ghostty_core::horizon::HorizonManager;
use ghostty_core::launcher::LauncherManager;
use ghostty_core::models::Instance;
use std::sync::Arc;

pub fn find_instance_by_id(target_id: &str) -> Option<Instance> {
    LauncherManager::load_instances()
        .unwrap_or_default()
        .into_iter()
        .find(|i| i.id == target_id)
}

pub fn parse_horizon_java_required(rest: &str) -> (i32, String) {
    match rest.split_once(':') {
        Some((m_str, detail)) => (
            m_str.trim().parse::<i32>().unwrap_or(25),
            detail.trim().to_string(),
        ),
        None => (25, rest.trim().to_string()),
    }
}

pub fn launch_instance_async(queue: Arc<QtEventQueue>, instance: Instance) {
    launch_instance_with_args_async(queue, instance, Vec::new());
}

pub fn launch_instance_with_args_async(
    queue: Arc<QtEventQueue>,
    instance: Instance,
    extra_args: Vec<String>,
) {
    let req_instance_id = instance.id.clone();
    let sink: SharedEventSink = queue.clone();
    shared_runtime().spawn(async move {
        let sink_task = sink.clone();
        let res = if instance.loader.eq_ignore_ascii_case("horizon") {
            HorizonManager::launch_instance(sink_task, instance).await
        } else {
            GameEngine::launch_game_with_args(sink_task, instance, extra_args).await
        };
        if let Err(err) = res {
            GameEngine::emit_log(sink.as_ref(), &format!("[ERROR] {err}"), "ERROR");
            if let Some(rest) = err.strip_prefix("JAVA_REQUIRED:") {
                let (major, msg) = parse_horizon_java_required(rest);
                queue.push_ui(AsyncUiUpdate::HorizonJavaRequired {
                    instance_id: req_instance_id,
                    major,
                    message: msg,
                });
            } else {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al iniciar Minecraft", "Failed to launch Minecraft")
                        .to_string(),
                    message: err,
                });
            }
            sink.emit(CoreEvent::GameExited);
        }
    });
}

pub fn stop_running_game() {
    let _ = GameEngine::kill_running_game();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_horizon_java_required_extracts_major_and_message() {
        assert_eq!(
            parse_horizon_java_required("25: Install JDK 25"),
            (25, "Install JDK 25".to_string())
        );
        assert_eq!(
            parse_horizon_java_required("missing runtime"),
            (25, "missing runtime".to_string())
        );
        assert_eq!(
            parse_horizon_java_required("21 : Need JDK 21"),
            (21, "Need JDK 21".to_string())
        );
    }
}
