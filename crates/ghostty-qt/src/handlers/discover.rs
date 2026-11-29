use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{is_en, shared_runtime, tr_bi};
use ghostty_core::curseforge::{strip_cf_prefix, CurseForgeClient};
use ghostty_core::modpack::ModpackEngine;
use ghostty_core::modrinth::ModrinthClient;
use ghostty_core::versions::VersionFetcher;
use std::sync::Arc;

pub struct DiscoverSearchParams {
    pub prov: String,
    pub query: String,
    pub loader: Option<String>,
    pub mc_version: Option<String>,
    pub project_type: String,
    pub sort_by: String,
}

pub fn build_search_params(
    provider: &str,
    query: &str,
    loader: &str,
    mc_version: &str,
    project_type: &str,
    sort_by: &str,
) -> DiscoverSearchParams {
    let prov = {
        let s = provider.trim().to_lowercase();
        if s.is_empty() {
            "modrinth".to_string()
        } else {
            s
        }
    };
    let pt_str = if project_type.is_empty() {
        "mod".to_string()
    } else {
        project_type.to_string()
    };
    let mut q = query.to_string();
    if prov == "ftb" {
        let trimmed = q.trim();
        if trimmed.is_empty() && pt_str == "modpack" {
            q = "ftb".to_string();
        } else if !trimmed.is_empty() && !trimmed.to_lowercase().contains("ftb") {
            q = format!("{trimmed} ftb");
        }
    }
    let l = {
        if loader.is_empty() || loader == "all" {
            None
        } else {
            Some(loader.to_string())
        }
    };
    let v = {
        if mc_version.is_empty() || mc_version == "all" {
            None
        } else {
            Some(mc_version.to_string())
        }
    };
    let idx = {
        if prov == "ftb" || sort_by.is_empty() {
            "downloads".to_string()
        } else {
            sort_by.to_string()
        }
    };
    DiscoverSearchParams {
        prov,
        query: q,
        loader: l,
        mc_version: v,
        project_type: pt_str,
        sort_by: idx,
    }
}

pub fn search_discover(
    queue: Arc<QtEventQueue>,
    params: DiscoverSearchParams,
) -> Result<(), &'static str> {
    if params.prov == "curseforge" && !CurseForgeClient::is_configured() {
        return Err("curseforge_no_key");
    }
    shared_runtime().spawn(async move {
        let search_res = if params.prov == "curseforge" {
            CurseForgeClient::search_mods(
                &params.query,
                params.loader.as_deref(),
                params.mc_version.as_deref(),
                &params.project_type,
                36,
                0,
                &params.sort_by,
            )
            .await
        } else {
            ModrinthClient::search_mods(
                &params.query,
                params.loader.as_deref(),
                params.mc_version.as_deref(),
                Some(params.project_type.as_str()),
                36,
                0,
                Some(params.sort_by.as_str()),
            )
            .await
        };
        match search_res {
            Ok(mut res) => {
                // Transcodifica miniaturas .webp (Modrinth) a PNG cacheado en paralelo para que Qt las renderice sin plugin WebP.
                let sem = Arc::new(tokio::sync::Semaphore::new(8));
                let mut icon_tasks = Vec::new();
                for (idx, hit) in res.hits.iter().enumerate() {
                    if let Some(ref icon_url) = hit.icon_url {
                        let lower = icon_url.to_ascii_lowercase();
                        if lower.contains(".webp") {
                            let url = icon_url.clone();
                            let permit_sem = sem.clone();
                            icon_tasks.push(tokio::spawn(async move {
                                let Ok(_permit) = permit_sem.acquire().await else {
                                    return (idx, None);
                                };
                                let cached = ghostty_core::thumbnails::cache_thumbnail_as_png(&url)
                                    .await
                                    .ok();
                                (idx, cached)
                            }));
                        }
                    }
                }
                for task in icon_tasks {
                    if let Ok((idx, Some(local_png))) = task.await {
                        if let Some(hit) = res.hits.get_mut(idx) {
                            hit.icon_url = Some(local_png);
                        }
                    }
                }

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
                    title: format!("Error buscando en {}", params.prov.to_uppercase()),
                    message: e,
                });
            }
        }
    });
    Ok(())
}

pub fn normalize_filter_opt(val: &str, ignore_vanilla: bool) -> Option<String> {
    if val.is_empty() || val == "all" || (ignore_vanilla && val == "vanilla") {
        None
    } else {
        Some(val.to_string())
    }
}

pub fn load_project_versions(
    queue: Arc<QtEventQueue>,
    pid: String,
    loader: &str,
    mc_version: &str,
) {
    let l = normalize_filter_opt(loader, true);
    let v = normalize_filter_opt(mc_version, false);
    shared_runtime().spawn(async move {
        let res = if pid.starts_with("cf:") {
            CurseForgeClient::get_project_versions(&pid, l.as_deref(), v.as_deref()).await
        } else {
            ModrinthClient::get_project_versions(&pid, l.as_deref(), v.as_deref()).await
        };
        match res {
            Ok(vers) => {
                let json = serde_json::to_string(&vers).unwrap_or_else(|_| "[]".to_string());
                queue.push_ui(AsyncUiUpdate::DiscoverVersions(json));
            }
            Err(_) => {
                queue.push_ui(AsyncUiUpdate::DiscoverVersions("[]".to_string()));
            }
        }
    });
}

#[allow(clippy::too_many_arguments)]
pub fn install_discover_item(
    queue: Arc<QtEventQueue>,
    inst_id: String,
    pid: String,
    title: String,
    ptype: String,
    icon_url: &str,
    loader: &str,
    mc_version: &str,
    target_vid: String,
) {
    let icon = if icon_url.is_empty() {
        None
    } else {
        Some(icon_url.to_string())
    };
    let l = normalize_filter_opt(loader, true);
    let v = normalize_filter_opt(mc_version, false);

    shared_runtime().spawn(async move {
        let is_curseforge = pid.starts_with("cf:");
        let vers = if is_curseforge {
            match CurseForgeClient::get_project_versions(&pid, l.as_deref(), v.as_deref()).await {
                Ok(list) if !list.is_empty() => list,
                _ => CurseForgeClient::get_project_versions(&pid, None, None)
                    .await
                    .unwrap_or_default(),
            }
        } else {
            match ModrinthClient::get_project_versions(&pid, l.as_deref(), v.as_deref()).await {
                Ok(list) if !list.is_empty() => list,
                _ => ModrinthClient::get_project_versions(&pid, None, None)
                    .await
                    .unwrap_or_default(),
            }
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
                title: tr_bi("Sin versión compatible", "No compatible version").to_string(),
                message: if is_en() {
                    format!("No compatible file found for {title}.")
                } else {
                    format!("No se encontró archivo compatible para {title}.")
                },
            });
            return;
        };
        let Some(file) = ver
            .files
            .iter()
            .find(|f| f.primary)
            .or_else(|| ver.files.first())
        else {
            return;
        };

        if ptype == "modpack" || file.filename.ends_with(".mrpack") {
            let resolved_pack_url = if is_curseforge && file.url.trim().is_empty() {
                let mod_id = strip_cf_prefix(&pid).unwrap_or(0);
                let fid = strip_cf_prefix(&ver.id).unwrap_or(0);
                match CurseForgeClient::resolve_download_url(mod_id, fid).await {
                    Ok(u) => u,
                    Err(e) => {
                        queue.push_ui(AsyncUiUpdate::Toast {
                            kind: "error".to_string(),
                            title: tr_bi("Descarga restringida", "Restricted download").to_string(),
                            message: e,
                        });
                        return;
                    }
                }
            } else {
                file.url.clone()
            };
            match ModpackEngine::install_online_modpack(
                queue.as_ref(),
                &resolved_pack_url,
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
                        title: tr_bi("Modpack instalado", "Modpack installed").to_string(),
                        message: inst.name,
                    });
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: tr_bi("Error instalando modpack", "Failed installing modpack")
                            .to_string(),
                        message: e,
                    });
                }
            }
        } else {
            if inst_id.is_empty() {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "warning".to_string(),
                    title: tr_bi("Selecciona una estancia", "Select an instance").to_string(),
                    message: tr_bi(
                        "Debes tener una estancia activa para instalar este contenido.",
                        "Select an active instance before installing this content.",
                    )
                    .to_string(),
                });
                return;
            }
            let install_res = if is_curseforge {
                CurseForgeClient::install_content_file(
                    &inst_id,
                    &pid,
                    Some(&ver.id),
                    &ptype,
                    &file.url,
                    &file.filename,
                )
                .await
            } else {
                ModrinthClient::install_mod_file(&inst_id, &file.url, &file.filename, Some(&ver.id))
                    .await
            };
            match install_res {
                Ok(_) => {
                    queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "success".to_string(),
                        title: tr_bi("Contenido instalado", "Content installed").to_string(),
                        message: format!("{} ({})", title, file.filename),
                    });
                }
                Err(e) => {
                    queue.push_ui(AsyncUiUpdate::Toast {
                        kind: "error".to_string(),
                        title: tr_bi("Error instalando archivo", "Failed installing file")
                            .to_string(),
                        message: e,
                    });
                }
            }
        }
    });
}

pub fn fetch_mojang_versions(queue: Arc<QtEventQueue>) {
    shared_runtime().spawn(async move {
        if let Ok(manifest) = VersionFetcher::fetch_mojang_manifest().await {
            let json =
                serde_json::to_string(&manifest.versions).unwrap_or_else(|_| "[]".to_string());
            queue.push_ui(AsyncUiUpdate::MojangVersions(json));
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn build_search_params_handles_ftb_and_all_filters() {
        let p = build_search_params("FTB", "", "all", "all", "modpack", "relevance");
        assert_eq!(p.prov, "ftb");
        assert_eq!(p.query, "ftb");
        assert_eq!(p.loader, None);
        assert_eq!(p.mc_version, None);
        assert_eq!(p.sort_by, "downloads");

        let p2 = build_search_params("ftb", "sky", "fabric", "1.20.4", "modpack", "newest");
        assert_eq!(p2.query, "sky ftb");
        assert_eq!(p2.loader.as_deref(), Some("fabric"));
    }
}
