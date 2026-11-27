use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{clean_file_url, is_en, shared_runtime, tr_bi};
use ghostty_core::instances::InstanceManager;
use ghostty_core::modrinth::ModrinthClient;
use serde::Deserialize;
use std::sync::Arc;

pub fn load_instance_mods(queue: Arc<QtEventQueue>, id: String, kind: &str) {
    let k = if kind.is_empty() {
        "mods".to_string()
    } else {
        kind.to_string()
    };
    shared_runtime().spawn_blocking(move || {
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

pub fn toggle_instance_mod(id: &str, filename: &str, kind: &str) -> bool {
    InstanceManager::toggle_content(id, filename, kind).is_ok()
}

pub fn delete_instance_mod(id: &str, filename: &str, kind: &str) -> bool {
    InstanceManager::delete_content(id, filename, kind).is_ok()
}

pub fn toggle_mod_pin(id: &str, filename: &str, kind: &str) -> Option<String> {
    ModrinthClient::toggle_content_pin(id, filename, kind)
        .ok()
        .map(|pinned| serde_json::to_string(&pinned).unwrap_or_else(|_| "[]".to_string()))
}

pub fn import_local_mods(id: &str, file_url: &str) -> Result<usize, String> {
    let path = clean_file_url(file_url).to_string_lossy().to_string();
    InstanceManager::import_local_content(id, &[path]).map(|v| v.len())
}

pub fn check_content_updates(queue: Arc<QtEventQueue>, id: String, k: String) {
    shared_runtime().spawn(async move {
        match ModrinthClient::check_content_updates(&id, &k).await {
            Ok(res) => {
                let count = res.updates.len();
                let json = serde_json::to_string(&res).unwrap_or_else(|_| "null".to_string());
                queue.push_ui(AsyncUiUpdate::ModUpdatesLoaded(json));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "info".to_string(),
                    title: tr_bi("Revisión completada", "Check complete").to_string(),
                    message: if is_en() {
                        format!("{count} update(s) available.")
                    } else {
                        format!("{count} actualización(es) disponible(s).")
                    },
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::CheckingUpdates(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error buscando actualizaciones", "Failed checking updates")
                        .to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn update_single_content(
    queue: Arc<QtEventQueue>,
    id: String,
    k: String,
    fname: String,
    ver: String,
) {
    shared_runtime().spawn(async move {
        match ModrinthClient::update_content_item(&id, &k, &fname, &ver).await {
            Ok(res) => {
                let mods = InstanceManager::list_content(&id, &k).unwrap_or_default();
                let pinned = ModrinthClient::get_pinned_content(&id, &k).unwrap_or_default();
                queue.push_ui(AsyncUiUpdate::ModsLoaded {
                    mods_json: serde_json::to_string(&mods).unwrap_or_else(|_| "[]".to_string()),
                    pinned_json: serde_json::to_string(&pinned)
                        .unwrap_or_else(|_| "[]".to_string()),
                });
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: tr_bi("Actualizado", "Updated").to_string(),
                    message: format!("{} -> v{}", res.updated_file.filename, res.version_number),
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al actualizar", "Update failed").to_string(),
                    message: e,
                });
            }
        }
    });
}

#[derive(Deserialize)]
pub struct BatchModUpdateItem {
    pub filename: String,
    pub latest_version_id: String,
}

pub fn update_all_content(
    queue: Arc<QtEventQueue>,
    id: String,
    k: String,
    updates_json: &str,
) -> bool {
    let items: Vec<BatchModUpdateItem> = serde_json::from_str(updates_json).unwrap_or_default();
    if id.is_empty() || items.is_empty() {
        return false;
    }
    shared_runtime().spawn(async move {
        let mut ok_cnt = 0usize;
        let mut err_cnt = 0usize;
        for item in &items {
            match ModrinthClient::update_content_item(
                &id,
                &k,
                &item.filename,
                &item.latest_version_id,
            )
            .await
            {
                Ok(_) => ok_cnt += 1,
                Err(_) => err_cnt += 1,
            }
        }
        let mods = InstanceManager::list_content(&id, &k).unwrap_or_default();
        let pinned = ModrinthClient::get_pinned_content(&id, &k).unwrap_or_default();
        queue.push_ui(AsyncUiUpdate::ModsLoaded {
            mods_json: serde_json::to_string(&mods).unwrap_or_else(|_| "[]".to_string()),
            pinned_json: serde_json::to_string(&pinned).unwrap_or_else(|_| "[]".to_string()),
        });
        let next_updates = ModrinthClient::check_content_updates(&id, &k)
            .await
            .ok()
            .and_then(|r| serde_json::to_string(&r).ok())
            .unwrap_or_else(|| "null".to_string());
        queue.push_ui(AsyncUiUpdate::ModUpdatesLoaded(next_updates));
        if ok_cnt > 0 {
            queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
        }
        queue.push_ui(AsyncUiUpdate::Toast {
            kind: if err_cnt == 0 {
                "success".to_string()
            } else {
                "warning".to_string()
            },
            title: tr_bi("Actualización en lote", "Batch update complete").to_string(),
            message: if is_en() {
                format!("{ok_cnt} updated, {err_cnt} failed.")
            } else {
                format!("{ok_cnt} actualizado(s), {err_cnt} con error.")
            },
        });
    });
    true
}

pub fn audit_instance_mods(queue: Arc<QtEventQueue>, id: String) {
    shared_runtime().spawn_blocking(move || {
        match ghostty_core::diagnostics::audit_instance_mods(&id) {
            Ok(report) => {
                let json = serde_json::to_string(&report).unwrap_or_else(|_| "null".to_string());
                queue.push_ui(AsyncUiUpdate::ModAuditLoaded(json));
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::AuditingMods(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: "Error verificando dependencias".to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn normalize_unique_deps(deps: Vec<String>) -> Vec<String> {
    let mut unique_deps: Vec<String> = Vec::new();
    for dep in deps {
        let trimmed = dep.trim().to_string();
        if !trimmed.is_empty() && !unique_deps.iter().any(|d| d.eq_ignore_ascii_case(&trimmed)) {
            unique_deps.push(trimmed);
        }
    }
    unique_deps
}

pub fn install_missing_dependencies(
    queue: Arc<QtEventQueue>,
    id: String,
    deps: Vec<String>,
) -> bool {
    if id.is_empty() {
        return false;
    }
    let unique_deps = normalize_unique_deps(deps);
    if unique_deps.is_empty() {
        return false;
    }
    shared_runtime().spawn(async move {
        let mut installed_files: Vec<String> = Vec::new();
        let mut errors: Vec<String> = Vec::new();
        for dep_id in &unique_deps {
            match ModrinthClient::resolve_and_install_dependency(&id, dep_id).await {
                Ok(info) => installed_files.push(info.filename),
                Err(err) => errors.push(format!("{dep_id}: {err}")),
            }
        }

        let mods = InstanceManager::list_content(&id, "mods").unwrap_or_default();
        let pinned = ModrinthClient::get_pinned_content(&id, "mods").unwrap_or_default();
        queue.push_ui(AsyncUiUpdate::ModsLoaded {
            mods_json: serde_json::to_string(&mods).unwrap_or_else(|_| "[]".to_string()),
            pinned_json: serde_json::to_string(&pinned).unwrap_or_else(|_| "[]".to_string()),
        });

        if let Ok(report) = ghostty_core::diagnostics::audit_instance_mods(&id) {
            let json = serde_json::to_string(&report).unwrap_or_else(|_| "null".to_string());
            queue.push_ui(AsyncUiUpdate::ModAuditLoaded(json));
        } else {
            queue.push_ui(AsyncUiUpdate::AuditingMods(false));
        }

        if !installed_files.is_empty() {
            queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
        }
        if errors.is_empty() {
            queue.push_ui(AsyncUiUpdate::Toast {
                kind: "success".to_string(),
                title: if installed_files.len() == 1 {
                    tr_bi("Dependencia instalada", "Dependency installed").to_string()
                } else {
                    tr_bi("Dependencias instaladas", "Dependencies installed").to_string()
                },
                message: installed_files.join(", "),
            });
        } else {
            queue.push_ui(AsyncUiUpdate::Toast {
                kind: if installed_files.is_empty() {
                    "error".to_string()
                } else {
                    "info".to_string()
                },
                title: tr_bi("Resultado de dependencias", "Dependency result").to_string(),
                message: errors.join(" | "),
            });
        }
    });
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalize_unique_deps_deduplicates_case_insensitively() {
        let out = normalize_unique_deps(vec![
            " fabric-api ".to_string(),
            "FABRIC-API".to_string(),
            "".to_string(),
            "sodium".to_string(),
        ]);
        assert_eq!(out, vec!["fabric-api", "sodium"]);
    }
}
