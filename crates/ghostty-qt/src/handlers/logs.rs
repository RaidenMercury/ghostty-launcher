use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::shared_runtime;
use ghostty_core::instances::InstanceManager;
use ghostty_core::launcher::LauncherManager;
use std::fs;
use std::sync::Arc;

#[derive(Debug, PartialEq, Eq)]
pub enum CrashFixOutcome {
    OpenModsTab,
    InstallJava(i32),
    UpdatedInstance(String),
    NoOp,
}

pub fn load_instance_logs(queue: Arc<QtEventQueue>, id: String) {
    shared_runtime().spawn_blocking(move || {
        let lines = InstanceManager::get_instance_dir(&id)
            .ok()
            .and_then(|dir| fs::read_to_string(dir.join("logs").join("latest.log")).ok())
            .map(|text| {
                let mut l: Vec<String> = text.lines().map(ToString::to_string).collect();
                if l.len() > 800 {
                    l = l.split_off(l.len() - 800);
                }
                l
            })
            .unwrap_or_default();
        queue.push_ui(AsyncUiUpdate::InstanceLogs(lines));
    });
}

pub fn analyze_instance_crash(queue: Arc<QtEventQueue>, id: String, live_lines: Vec<String>) {
    shared_runtime().spawn_blocking(move || {
        match ghostty_core::diagnostics::analyze_instance_crash_with_live(&id, &live_lines) {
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

pub fn resolve_crash_fix_action(kind: &str, payload: &str) -> Option<CrashFixOutcome> {
    match kind {
        "open_mods" => Some(CrashFixOutcome::OpenModsTab),
        "install_java" => Some(CrashFixOutcome::InstallJava(
            payload.parse::<i32>().unwrap_or(21),
        )),
        _ => None,
    }
}

pub fn apply_crash_fix(id: &str, kind: &str, payload: &str) -> CrashFixOutcome {
    if let Some(early) = resolve_crash_fix_action(kind, payload) {
        return early;
    }
    let instances = LauncherManager::load_instances().unwrap_or_default();
    if let Some(mut inst) = instances.into_iter().find(|i| i.id == id) {
        if kind == "switch_java" {
            inst.java_path = payload.to_string();
        } else if kind == "bump_ram_capped" {
            if let Ok(ram) = payload.parse::<u64>() {
                inst.max_ram_mb = Some(ram);
            }
        }
        if InstanceManager::update_instance(inst).is_ok() {
            return CrashFixOutcome::UpdatedInstance(payload.to_string());
        }
    }
    CrashFixOutcome::NoOp
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolve_crash_fix_action_handles_tabs_and_java_major() {
        assert_eq!(
            resolve_crash_fix_action("open_mods", ""),
            Some(CrashFixOutcome::OpenModsTab)
        );
        assert_eq!(
            resolve_crash_fix_action("install_java", "17"),
            Some(CrashFixOutcome::InstallJava(17))
        );
        assert_eq!(
            resolve_crash_fix_action("install_java", "bad"),
            Some(CrashFixOutcome::InstallJava(21))
        );
        assert_eq!(resolve_crash_fix_action("switch_java", "/bin/java"), None);
    }
}
