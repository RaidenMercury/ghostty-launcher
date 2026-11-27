use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{clean_file_url, is_en, shared_runtime, tr_bi};
use ghostty_core::instances::InstanceManager;
use ghostty_core::launcher::LauncherManager;
use ghostty_core::models::Instance;
use ghostty_core::modpack::ModpackEngine;
use std::sync::Arc;

pub struct CreateInstanceInput {
    pub name: String,
    pub mc_version: String,
    pub loader: String,
    pub icon: String,
    pub max_ram_mb: u64,
    pub jvm_args: Option<String>,
    pub pre_launch: Option<String>,
}

impl CreateInstanceInput {
    pub fn from_raw(
        name: &str,
        mc_version: &str,
        loader: &str,
        icon: &str,
        max_ram_mb: i32,
        jvm_args: &str,
        pre_launch: &str,
    ) -> Result<Self, (String, String)> {
        let clean_name = name.trim().to_string();
        if clean_name.is_empty() {
            return Err((
                "Nombre requerido".to_string(),
                "Introduce un nombre para la nueva estancia.".to_string(),
            ));
        }
        let icon_s = {
            let s = icon.trim().to_string();
            if s.is_empty() {
                "minecraft".to_string()
            } else {
                s
            }
        };
        let jvm_opt = {
            let s = jvm_args.trim().to_string();
            if s.is_empty() {
                None
            } else {
                Some(s)
            }
        };
        let pre_opt = {
            let s = pre_launch.trim().to_string();
            if s.is_empty() {
                None
            } else {
                Some(s)
            }
        };
        Ok(Self {
            name: clean_name,
            mc_version: mc_version.trim().to_string(),
            loader: loader.trim().to_string(),
            icon: icon_s,
            max_ram_mb: max_ram_mb.max(1024) as u64,
            jvm_args: jvm_opt,
            pre_launch: pre_opt,
        })
    }
}

pub struct UpdateInstanceInput<'a> {
    pub id: &'a str,
    pub name: &'a str,
    pub group_name: &'a str,
    pub icon: &'a str,
    pub favorite: bool,
    pub min_ram_mb: i32,
    pub max_ram_mb: i32,
    pub java_path: &'a str,
    pub jvm_args: &'a str,
    pub pre_launch: &'a str,
    pub post_exit: &'a str,
    pub server_auto_connect: &'a str,
    pub res_width: i32,
    pub res_height: i32,
    pub fullscreen: bool,
}

pub fn create_instance_async(queue: Arc<QtEventQueue>, input: CreateInstanceInput) {
    shared_runtime().spawn(async move {
        let res: Result<_, String> = async {
            let mut loader_version: Option<String> = None;
            let loader_lower = input.loader.to_ascii_lowercase();
            if loader_lower == "forge" || loader_lower == "neoforge" {
                let id = ghostty_core::forge::ForgeInstaller::install(
                    &input.mc_version,
                    &loader_lower,
                    None,
                )
                .await?;
                loader_version = Some(if loader_lower == "forge" {
                    id.trim_start_matches(&format!("{}-forge-", input.mc_version))
                        .to_string()
                } else {
                    id.trim_start_matches("neoforge-").to_string()
                });
            }
            InstanceManager::create_instance(
                input.name.clone(),
                input.mc_version,
                input.loader,
                loader_version,
                Some(input.icon),
                Some(1024),
                Some(input.max_ram_mb),
                input.jvm_args,
                input.pre_launch,
            )
        }
        .await;

        match res {
            Ok(inst) => {
                queue.push_ui(AsyncUiUpdate::InstancesChanged {
                    select_id: Some(inst.id),
                });
                queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: tr_bi("Estancia creada", "Instance created").to_string(),
                    message: if is_en() {
                        format!("\"{}\" is ready to play.", inst.name)
                    } else {
                        format!("\"{}\" está lista para jugar.", inst.name)
                    },
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al crear estancia", "Failed to create instance")
                        .to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn update_instance_fields(input: UpdateInstanceInput<'_>) -> Option<Result<String, String>> {
    let instances = LauncherManager::load_instances().unwrap_or_default();
    let mut inst = instances.into_iter().find(|i| i.id == input.id)?;

    let n = input.name.trim().to_string();
    if !n.is_empty() {
        inst.name = n;
    }
    let g = input.group_name.trim().to_string();
    inst.group = if g.is_empty() { None } else { Some(g) };
    let ic = input.icon.trim().to_string();
    if !ic.is_empty() {
        inst.icon = Some(ic);
    }
    inst.favorite = input.favorite;
    inst.min_ram_mb = Some(input.min_ram_mb.max(512) as u64);
    inst.max_ram_mb = Some(input.max_ram_mb.max(1024) as u64);

    inst.java_path = input.java_path.trim().to_string();
    inst.custom_jvm_args = input.jvm_args.trim().to_string();

    let pr = input.pre_launch.trim().to_string();
    inst.pre_launch_hook = if pr.is_empty() { None } else { Some(pr) };

    let po = input.post_exit.trim().to_string();
    inst.post_exit_command = if po.is_empty() { None } else { Some(po) };

    let sv = input.server_auto_connect.trim().to_string();
    inst.server_auto_connect = if sv.is_empty() {
        None
    } else {
        Some(serde_json::Value::String(sv))
    };

    inst.resolution = Some(serde_json::json!({
        "width": input.res_width.max(640),
        "height": input.res_height.max(480),
        "fullscreen": input.fullscreen,
    }));

    let updated_name = inst.name.clone();
    Some(InstanceManager::update_instance(inst).map(|_| updated_name))
}

pub fn duplicate_instance_by_id(id: &str) -> Result<Instance, String> {
    InstanceManager::duplicate_instance(id)
}

pub fn delete_instance_by_id(id: &str) -> Result<(), String> {
    InstanceManager::delete_instance(id).map(|_| ())
}

pub fn export_instance_async(queue: Arc<QtEventQueue>, id: String, fmt: String) {
    shared_runtime().spawn(async move {
        match ghostty_core::export::export(&id, &fmt).await {
            Ok(out_path) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: format!(
                        "{} ({})",
                        tr_bi("Exportado", "Exported"),
                        fmt.to_uppercase()
                    ),
                    message: out_path,
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al exportar", "Export failed").to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn import_mrpack_async(queue: Arc<QtEventQueue>, file_url: &str, custom_name: &str) {
    let path = clean_file_url(file_url);
    let cname = {
        let s = custom_name.trim().to_string();
        if s.is_empty() {
            None
        } else {
            Some(s)
        }
    };
    shared_runtime().spawn(async move {
        match ModpackEngine::import_mrpack(queue.as_ref(), &path, cname, None).await {
            Ok(inst) => {
                queue.push_ui(AsyncUiUpdate::InstancesChanged {
                    select_id: Some(inst.id),
                });
                queue.push_ui(AsyncUiUpdate::Burst("install".to_string()));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: tr_bi("Modpack importado", "Modpack imported").to_string(),
                    message: inst.name,
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::InstancesChanged { select_id: None });
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error al importar modpack", "Failed to import modpack")
                        .to_string(),
                    message: e,
                });
            }
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn create_instance_input_rejects_blank_name_and_clamps_ram() {
        assert!(
            CreateInstanceInput::from_raw("   ", "1.21.4", "vanilla", "", 4096, "", "").is_err()
        );

        let ok = CreateInstanceInput::from_raw(
            "  My Pack  ",
            " 1.21.4 ",
            "fabric",
            "",
            256,
            "  ",
            " echo hi ",
        )
        .unwrap();
        assert_eq!(ok.name, "My Pack");
        assert_eq!(ok.mc_version, "1.21.4");
        assert_eq!(ok.icon, "minecraft");
        assert_eq!(ok.max_ram_mb, 1024);
        assert_eq!(ok.jvm_args, None);
        assert_eq!(ok.pre_launch.as_deref(), Some("echo hi"));
    }
}
