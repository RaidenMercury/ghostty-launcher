use crate::events::{CoreEvent, EventSink};
use crate::instances::InstanceManager;
use crate::launcher::LauncherManager;
use crate::models::Instance;
use crate::modpack::ModpackProgress;
use crate::modrinth::ModrinthClient;
use crate::security::acquire_instance_lock;
use std::fs;
use std::path::{Path, PathBuf};
use uuid::Uuid;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum OptimizationPreset {
    CompetitiveFps,
    ShadersReady,
}

impl OptimizationPreset {
    pub fn from_id(id: &str) -> Result<Self, String> {
        match id.trim().to_ascii_lowercase().as_str() {
            "competitive_fps" | "fps" | "competitive" => Ok(Self::CompetitiveFps),
            "shaders_ready" | "shaders" | "iris" => Ok(Self::ShadersReady),
            other => Err(format!("Preset desconocido: {other}")),
        }
    }

    pub fn display_name(self) -> &'static str {
        match self {
            Self::CompetitiveFps => "Competitive FPS",
            Self::ShadersReady => "Shaders Ready (Iris)",
        }
    }

    pub fn project_slugs(self) -> &'static [&'static str] {
        match self {
            Self::CompetitiveFps => &[
                "fabric-api",
                "sodium",
                "lithium",
                "ferrite-core",
                "entityculling",
                "immediatelyfast",
            ],
            Self::ShadersReady => &[
                "fabric-api",
                "sodium",
                "iris",
                "lithium",
                "ferrite-core",
                "entityculling",
            ],
        }
    }
}

/// Applies an immutable curated optimization preset to a Fabric/Quilt instance
/// transactionally: snapshots `mods/` before applying and rolls back on any error.
pub async fn apply_fps_preset(
    app: &dyn EventSink,
    instance_id: &str,
    preset_id: &str,
) -> Result<Vec<String>, String> {
    let preset = OptimizationPreset::from_id(preset_id)?;
    let _lock = acquire_instance_lock(instance_id).await;

    let instances = LauncherManager::load_instances()?;
    let instance = instances
        .into_iter()
        .find(|i| i.id == instance_id)
        .ok_or_else(|| "La instancia no existe".to_string())?;

    let loader_lower = instance.loader.trim().to_ascii_lowercase();
    if loader_lower != "fabric" && loader_lower != "quilt" {
        return Err(format!(
            "Los presets de optimización actuales requieren Fabric o Quilt (esta instancia usa '{}').",
            instance.loader
        ));
    }

    let mods_dir = InstanceManager::get_mods_dir(instance_id)?;
    fs::create_dir_all(&mods_dir).map_err(|e| e.to_string())?;

    // Snapshot existing mods/ entries for rollback
    let backup_dir = mods_dir.join(format!(".preset_backup_{}", Uuid::new_v4()));
    fs::create_dir_all(&backup_dir).map_err(|e| e.to_string())?;
    let mut existing_files: Vec<PathBuf> = Vec::new();
    if let Ok(rd) = fs::read_dir(&mods_dir) {
        for entry in rd.flatten() {
            let p = entry.path();
            if p.is_file() {
                if let Some(name) = p.file_name() {
                    let _ = fs::copy(&p, backup_dir.join(name));
                    existing_files.push(p);
                }
            }
        }
    }

    let slugs = preset.project_slugs();
    let total = slugs.len();
    let mut installed = Vec::new();

    let apply_res: Result<(), String> = async {
        for (idx, slug) in slugs.iter().enumerate() {
            app.emit(CoreEvent::ModpackProgress(ModpackProgress {
                current: idx + 1,
                total,
                filename: format!("{} ({})", slug, preset.display_name()),
            }));

            let mut versions = ModrinthClient::get_project_versions(
                slug,
                Some(&loader_lower),
                Some(&instance.mc_version),
            )
            .await?;
            crate::modrinth::sort_versions_by_stability_and_date(&mut versions);

            let Some(ver) = versions.into_iter().next() else {
                return Err(format!(
                    "No hay versión de '{slug}' compatible con {} {}",
                    instance.loader, instance.mc_version
                ));
            };

            let Some(primary) = ver.files.iter().find(|f| f.primary).or_else(|| ver.files.first()) else {
                return Err(format!("'{slug}' no tiene archivo descargable"));
            };

            let info = ModrinthClient::install_mod_file(
                instance_id,
                &primary.url,
                &primary.filename,
                Some(&ver.id),
            )
            .await?;
            installed.push(info.filename);
        }
        Ok(())
    }
    .await;

    if let Err(err) = apply_res {
        rollback_mods_snapshot(&mods_dir, &backup_dir, &existing_files);
        let _ = fs::remove_dir_all(&backup_dir);
        return Err(format!("Preset revertido tras fallo: {err}"));
    }

    let _ = fs::remove_dir_all(&backup_dir);
    Ok(installed)
}

fn rollback_mods_snapshot(mods_dir: &Path, backup_dir: &Path, original_files: &[PathBuf]) {
    if let Ok(rd) = fs::read_dir(mods_dir) {
        for entry in rd.flatten() {
            let p = entry.path();
            if p.is_file() {
                let _ = fs::remove_file(&p);
            }
        }
    }
    for orig in original_files {
        if let Some(name) = orig.file_name() {
            let src = backup_dir.join(name);
            if src.is_file() {
                let _ = fs::copy(&src, orig);
            }
        }
    }
}

/// Ensures `options.txt` contains `pauseOnLostFocus:false` when Creator Mode is active,
/// preserving all other user settings atomically.
pub fn apply_creator_mode_options(instance_dir: &Path) -> Result<(), String> {
    let options_path = instance_dir.join("options.txt");
    let existing = fs::read_to_string(&options_path).unwrap_or_default();
    let mut lines: Vec<String> = Vec::new();
    let mut found = false;
    for line in existing.lines() {
        if line.starts_with("pauseOnLostFocus:") {
            lines.push("pauseOnLostFocus:false".to_string());
            found = true;
        } else {
            lines.push(line.to_string());
        }
    }
    if !found {
        lines.push("pauseOnLostFocus:false".to_string());
    }
    let out = format!("{}\n", lines.join("\n"));
    crate::security::atomic_write(&options_path, out.as_bytes(), None)
}

/// Builds a clean Markdown modlist for video descriptions / Discord sharing.
pub fn build_modlist_markdown(instance: &Instance) -> Result<String, String> {
    let mods = InstanceManager::list_content(&instance.id, "mods")?;
    let mut out = format!(
        "### {} ({} · Minecraft {})\n",
        instance.name,
        instance.loader.to_uppercase(),
        instance.mc_version
    );
    if mods.is_empty() {
        out.push_str("- *Sin mods instalados*\n");
        return Ok(out);
    }
    for m in mods.iter().filter(|m| m.enabled) {
        out.push_str(&format!("- `{}`\n", m.filename));
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn preset_id_parsing_and_creator_options_work() {
        assert_eq!(
            OptimizationPreset::from_id("competitive_fps").unwrap(),
            OptimizationPreset::CompetitiveFps
        );
        assert_eq!(
            OptimizationPreset::from_id("shaders_ready").unwrap(),
            OptimizationPreset::ShadersReady
        );
        assert!(OptimizationPreset::from_id("unknown").is_err());

        let tmp = std::env::temp_dir().join(format!("ghostty_creator_test_{}", Uuid::new_v4()));
        fs::create_dir_all(&tmp).unwrap();
        fs::write(tmp.join("options.txt"), "fov:90.0\npauseOnLostFocus:true\n").unwrap();
        apply_creator_mode_options(&tmp).unwrap();
        let updated = fs::read_to_string(tmp.join("options.txt")).unwrap();
        assert!(updated.contains("fov:90.0"));
        assert!(updated.contains("pauseOnLostFocus:false"));
        assert!(!updated.contains("pauseOnLostFocus:true"));
        let _ = fs::remove_dir_all(&tmp);
    }
}
