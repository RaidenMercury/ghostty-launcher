//! Detección de runtimes Java instalados en el sistema.
//!
//! No descarga nada: solo localiza binarios y verifica que respondan. La descarga
//! automática (Adoptium) llega en F1. Sin esto, Ajustes mostraba JVMs simuladas.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::process::Command;

use crate::launcher::LauncherManager;
use crate::models::SystemJavaInfo;

pub mod adoptium;
pub mod disco;
pub mod zulu;

/// Java mínimo que exige una versión de Minecraft.
pub fn required_major(mc_version: &str) -> u32 {
    let parts: Vec<u32> = mc_version
        .split('.')
        .filter_map(|p| p.parse().ok())
        .collect();
    match parts.as_slice() {
        [major, ..] if *major >= 24 => 25,
        [1, minor, ..] if *minor >= 21 => 21,
        [1, 20, patch, ..] if *patch >= 5 => 21,
        [1, minor, ..] if *minor >= 17 => 17,
        [1, 16, ..] => 16,
        _ => {
            let lower = mc_version.to_ascii_lowercase();
            if lower.starts_with("26") || lower.starts_with("25") {
                25
            } else if lower.starts_with("24") {
                21
            } else {
                8
            }
        }
    }
}

/// Runtime gestionado/detectado más adecuado para la versión de Minecraft.
pub fn pick_for(mc_version: &str) -> Option<String> {
    pick_for_major(required_major(mc_version))
}

/// Runtime gestionado/detectado según versión mayor de Java requerida.
/// Prioriza la versión exacta (para máxima estabilidad con mods y JPMS),
/// o en su defecto la menor disponible >= needed.
pub fn pick_for_major(needed: u32) -> Option<String> {
    let runtimes = JavaDetector::detect();
    if runtimes.is_empty() {
        return None;
    }

    // 1. Versión exacta recomendada
    if let Some(exact) = runtimes.iter().find(|r| r.major_version == needed) {
        return Some(exact.path.clone());
    }

    // 2. Menor runtime compatible >= needed (nunca caer a una JVM más vieja incompatible)
    let mut sorted = runtimes.clone();
    sorted.sort_by_key(|r| r.major_version);
    sorted
        .iter()
        .find(|r| r.major_version >= needed)
        .map(|r| r.path.clone())
}

pub struct JavaDetector;

impl JavaDetector {
    pub fn detect() -> Vec<SystemJavaInfo> {
        let mut found: BTreeMap<PathBuf, SystemJavaInfo> = BTreeMap::new();

        for candidate in Self::candidates() {
            if !candidate.is_file() {
                continue;
            }
            let key = std::fs::canonicalize(&candidate).unwrap_or_else(|_| candidate.clone());
            if found.contains_key(&key) {
                continue;
            }
            if let Some(info) = Self::probe(&candidate) {
                found.insert(key, info);
            }
        }

        let mut runtimes: Vec<SystemJavaInfo> = found.into_values().collect();
        runtimes.sort_by(|a, b| {
            b.major_version
                .cmp(&a.major_version)
                .then_with(|| a.path.cmp(&b.path))
        });
        runtimes
    }

    fn candidates() -> Vec<PathBuf> {
        let exe = if cfg!(windows) { "java.exe" } else { "java" };
        let bin = |home: &Path| home.join("bin").join(exe);

        let mut list = Vec::new();

        // Runtimes gestionados por el launcher (carpeta reservada desde 0.1.0).
        if let Ok(root) = LauncherManager::get_root_dir() {
            if let Ok(entries) = std::fs::read_dir(root.join("runtimes")) {
                for entry in entries.flatten() {
                    let base = entry.path();
                    list.push(bin(&base));
                    // Los paquetes extraídos traen una carpeta interna (jdk-21…-jre/bin/java).
                    if let Some(found) = find_java_binary(&base, 4) {
                        list.push(found);
                    }
                }
            }
        }

        // Ruta elegida por el usuario en Ajustes.
        if let Ok(config) = LauncherManager::load_config() {
            if !config.java_path.trim().is_empty() && config.java_path != "java" {
                list.push(PathBuf::from(config.java_path));
            }
        }

        if let Some(home) = std::env::var_os("JAVA_HOME") {
            list.push(bin(Path::new(&home)));
        }

        if let Some(path) = std::env::var_os("PATH") {
            for dir in std::env::split_paths(&path) {
                list.push(dir.join(exe));
            }
        }

        let mut roots: Vec<PathBuf> = if cfg!(windows) {
            vec![
                PathBuf::from(r"C:\Program Files\Java"),
                PathBuf::from(r"C:\Program Files\Eclipse Adoptium"),
                PathBuf::from(r"C:\Program Files\Microsoft"),
            ]
        } else if cfg!(target_os = "macos") {
            vec![PathBuf::from("/Library/Java/JavaVirtualMachines")]
        } else {
            vec![
                PathBuf::from("/usr/lib/jvm"),
                PathBuf::from("/usr/java"),
                PathBuf::from("/opt/java"),
                PathBuf::from("/usr/local/java"),
            ]
        };

        if let Some(home_dir) = dirs::home_dir() {
            roots.push(home_dir.join(".jdks"));
            roots.push(home_dir.join(".sdkman").join("candidates").join("java"));
        }

        for root in roots {
            let Ok(entries) = std::fs::read_dir(&root) else {
                continue;
            };
            for entry in entries.flatten() {
                let home = entry.path();
                list.push(bin(&home));
                // macOS: .../Contents/Home/bin/java
                list.push(bin(&home.join("Contents").join("Home")));
            }
        }

        list
    }

    pub fn has_javac_for_java(java_path: &Path) -> bool {
        let javac_name = if cfg!(windows) { "javac.exe" } else { "javac" };
        if java_path.with_file_name(javac_name).is_file() {
            return true;
        }
        std::fs::canonicalize(java_path)
            .ok()
            .is_some_and(|resolved| resolved.with_file_name(javac_name).is_file())
    }

    pub fn probe(path: &Path) -> Option<SystemJavaInfo> {
        let output = Command::new(path)
            .args(["-XshowSettings:properties", "-version"])
            .output()
            .ok()?;
        if !output.status.success() {
            return None;
        }

        // `java -version` escribe en stderr por diseño.
        let text = String::from_utf8_lossy(&output.stderr);
        let version = property(&text, "java.version")?;
        let vendor = property(&text, "java.vendor").unwrap_or_default();

        Some(SystemJavaInfo {
            path: path.to_string_lossy().to_string(),
            version: if vendor.is_empty() {
                version.clone()
            } else {
                format!("{version} ({vendor})")
            },
            major_version: major_version(&version)?,
            is_valid: true,
            has_javac: Self::has_javac_for_java(path),
        })
    }
}

/// Busca `bin/java` dentro de un runtime extraído (el tar trae una carpeta interna).
pub(crate) fn find_java_binary(root: &Path, max_depth: usize) -> Option<PathBuf> {
    let exe = if cfg!(windows) { "java.exe" } else { "java" };
    walkdir::WalkDir::new(root)
        .max_depth(max_depth)
        .into_iter()
        .filter_map(Result::ok)
        .find(|entry| {
            entry.file_type().is_file()
                && entry.file_name() == exe
                && entry.path().parent().is_some_and(|p| p.ends_with("bin"))
        })
        .map(|entry| entry.into_path())
}

fn property(block: &str, key: &str) -> Option<String> {
    block
        .lines()
        .find_map(|line| line.trim().strip_prefix(key)?.trim().strip_prefix('='))
        .map(|value| value.trim().to_string())
}

/// `1.8.0_402` → 8, `21.0.6` → 21, `17` → 17.
fn major_version(version: &str) -> Option<u32> {
    let digits = version.strip_prefix("1.").unwrap_or(version);
    let end = digits
        .find(|c: char| !c.is_ascii_digit())
        .unwrap_or(digits.len());
    digits[..end].parse().ok()
}

#[cfg(test)]
mod tests {
    use super::{major_version, property};

    #[test]
    fn parses_legacy_and_modern_versions() {
        assert_eq!(major_version("1.8.0_402"), Some(8));
        assert_eq!(major_version("21.0.6"), Some(21));
        assert_eq!(major_version("17"), Some(17));
        assert_eq!(major_version("banana"), None);
    }

    #[test]
    fn reads_properties_block() {
        let block = "    java.version = 21.0.6\n    java.vendor = Eclipse Adoptium\n";
        assert_eq!(property(block, "java.version").as_deref(), Some("21.0.6"));
        assert_eq!(property(block, "java.vendor").as_deref(), Some("Eclipse Adoptium"));
        assert_eq!(property(block, "java.home"), None);
    }

    #[test]
    fn detects_sibling_javac_binary() {
        let dir = std::env::temp_dir().join(format!("ghostty_javac_test_{}", uuid::Uuid::new_v4()));
        let bin_dir = dir.join("bin");
        std::fs::create_dir_all(&bin_dir).unwrap();
        let java_bin = bin_dir.join(if cfg!(windows) { "java.exe" } else { "java" });
        std::fs::write(&java_bin, "").unwrap();
        assert!(!super::JavaDetector::has_javac_for_java(&java_bin));

        let javac_bin = bin_dir.join(if cfg!(windows) { "javac.exe" } else { "javac" });
        std::fs::write(&javac_bin, "").unwrap();
        assert!(super::JavaDetector::has_javac_for_java(&java_bin));

        let _ = std::fs::remove_dir_all(&dir);
    }
}
