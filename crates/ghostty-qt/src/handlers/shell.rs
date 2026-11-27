use crate::bridge::util::{
    clean_file_url, dir_size_bytes, encode_base64, is_en, spawn_host_open, tr_bi,
};
use ghostty_core::instances::InstanceManager;
use ghostty_core::launcher::LauncherManager;
use std::collections::HashSet;
use std::fs;
use std::path::PathBuf;

pub fn open_instance_folder(instance_id: &str) {
    if let Ok(dir) = InstanceManager::get_instance_dir(instance_id) {
        let _ = fs::create_dir_all(&dir);
        spawn_host_open(&dir.to_string_lossy());
    }
}

pub fn open_launcher_folder() {
    if let Ok(dir) = LauncherManager::get_root_dir() {
        let _ = LauncherManager::ensure_structure();
        spawn_host_open(&dir.to_string_lossy());
    }
}

pub fn open_runtimes_folder() {
    if let Ok(dir) = LauncherManager::get_root_dir() {
        let runtimes = dir.join("runtimes");
        let _ = fs::create_dir_all(&runtimes);
        spawn_host_open(&runtimes.to_string_lossy());
    }
}

pub fn clear_launcher_cache() -> Option<(String, String, String)> {
    let root = LauncherManager::get_root_dir().ok()?;
    let cache_dir = root.join("caches");
    let freed_bytes = if cache_dir.exists() {
        dir_size_bytes(&cache_dir)
    } else {
        0
    };
    let _ = fs::remove_dir_all(&cache_dir);
    let _ = fs::create_dir_all(&cache_dir);
    let freed_mb = freed_bytes as f64 / (1024.0 * 1024.0);
    let msg = if is_en() {
        format!("Freed {:.2} MB from temporary cache.", freed_mb)
    } else {
        format!("Se liberaron {:.2} MB de caché temporal.", freed_mb)
    };
    Some((
        "success".to_string(),
        tr_bi("Caché temporal limpiada", "Temporary cache cleared").to_string(),
        msg,
    ))
}

pub fn is_safe_external_url(url: &str) -> bool {
    ghostty_core::security::is_safe_external_url(url)
}

pub fn open_external_url(url: &str) {
    if is_safe_external_url(url) {
        spawn_host_open(url);
    }
}

fn user_home_dir() -> PathBuf {
    std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .map(PathBuf::from)
        .unwrap_or_else(|_| {
            if cfg!(windows) {
                PathBuf::from("C:\\")
            } else {
                PathBuf::from("/")
            }
        })
}

pub fn default_picker_dir(kind: &str) -> String {
    if kind == "java_bin" {
        let jvm = if cfg!(windows) {
            PathBuf::from("C:\\Program Files\\Java")
        } else {
            PathBuf::from("/usr/lib/jvm")
        };
        if jvm.is_dir() {
            return jvm.to_string_lossy().to_string();
        }
    }
    let home = user_home_dir();
    let downloads = home.join("Downloads");
    let descargas = home.join("Descargas");
    let chosen = if downloads.is_dir() {
        downloads
    } else if descargas.is_dir() {
        descargas
    } else if home.is_dir() {
        home
    } else {
        user_home_dir()
    };
    chosen.to_string_lossy().to_string()
}

pub fn list_directory_json(dir_path: &str, extensions_csv: &str) -> String {
    let home = user_home_dir();
    let requested = if dir_path.trim().is_empty() {
        home.clone()
    } else {
        clean_file_url(dir_path)
    };
    let target = if requested.is_dir() {
        requested
    } else if home.is_dir() {
        home.clone()
    } else {
        PathBuf::from("/")
    };
    let canon = fs::canonicalize(&target).unwrap_or(target);

    let exts: Vec<String> = extensions_csv
        .split(',')
        .map(|s| s.trim().trim_start_matches('.').to_ascii_lowercase())
        .filter(|s| !s.is_empty() && s != "*")
        .collect();

    const MAX_LIST_ENTRIES: usize = 1000;
    let mut dirs = Vec::new();
    let mut files = Vec::new();
    if let Ok(rd) = fs::read_dir(&canon) {
        for entry in rd.flatten() {
            if dirs.len() + files.len() >= MAX_LIST_ENTRIES {
                break;
            }
            let name = entry.file_name().to_string_lossy().to_string();
            if name.starts_with('.') {
                continue;
            }
            let p = entry.path();
            if p.is_dir() {
                dirs.push(serde_json::json!({
                    "name": name,
                    "path": p.to_string_lossy(),
                    "is_dir": true,
                    "size": 0
                }));
            } else {
                if !exts.is_empty() {
                    let ext = p
                        .extension()
                        .and_then(|e| e.to_str())
                        .map(|s| s.to_ascii_lowercase())
                        .unwrap_or_default();
                    if !exts.iter().any(|allowed| allowed == &ext) {
                        continue;
                    }
                }
                let size = entry.metadata().map(|m| m.len()).unwrap_or(0);
                files.push(serde_json::json!({
                    "name": name,
                    "path": p.to_string_lossy(),
                    "is_dir": false,
                    "size": size
                }));
            }
        }
    }

    dirs.sort_by(|a, b| {
        a["name"]
            .as_str()
            .unwrap_or("")
            .to_lowercase()
            .cmp(&b["name"].as_str().unwrap_or("").to_lowercase())
    });
    files.sort_by(|a, b| {
        a["name"]
            .as_str()
            .unwrap_or("")
            .to_lowercase()
            .cmp(&b["name"].as_str().unwrap_or("").to_lowercase())
    });
    dirs.extend(files);

    let mut quick = Vec::new();
    let candidates = [
        ("Inicio", home.clone()),
        ("Descargas", home.join("Downloads")),
        ("Descargas", home.join("Descargas")),
        ("Escritorio", home.join("Desktop")),
        ("Escritorio", home.join("Escritorio")),
        ("Documentos", home.join("Documents")),
        ("Documentos", home.join("Documentos")),
    ];
    let mut seen_quick = HashSet::new();
    for (label, path) in candidates {
        if path.is_dir() && seen_quick.insert(path.clone()) {
            quick.push(serde_json::json!({
                "label": label,
                "path": path.to_string_lossy()
            }));
        }
    }
    if let Ok(root_dir) = LauncherManager::get_root_dir() {
        if root_dir.is_dir() {
            quick.push(serde_json::json!({
                "label": "Ghostty",
                "path": root_dir.to_string_lossy()
            }));
        }
    }

    let parent = canon
        .parent()
        .map(|p| p.to_string_lossy().to_string())
        .unwrap_or_default();

    serde_json::json!({
        "path": canon.to_string_lossy(),
        "parent": parent,
        "quick_places": quick,
        "entries": dirs
    })
    .to_string()
}

pub fn read_local_image_data_url(file_url: &str) -> String {
    const MAX_IMAGE_BYTES: u64 = 10 * 1024 * 1024;
    let path = clean_file_url(file_url);
    let Ok(meta) = fs::metadata(&path) else {
        return String::new();
    };
    if !meta.is_file() || meta.len() == 0 || meta.len() > MAX_IMAGE_BYTES {
        return String::new();
    }
    let Ok(bytes) = fs::read(&path) else {
        return String::new();
    };
    if bytes.len() as u64 > MAX_IMAGE_BYTES {
        return String::new();
    }
    let mime = if bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        "image/png"
    } else if bytes.starts_with(&[0xFF, 0xD8, 0xFF]) {
        "image/jpeg"
    } else if bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        "image/webp"
    } else if bytes.starts_with(b"GIF87a") || bytes.starts_with(b"GIF89a") {
        "image/gif"
    } else {
        return String::new();
    };
    let b64 = encode_base64(&bytes);
    format!("data:{mime};base64,{b64}")
}

pub fn capture_dir() -> String {
    std::env::var("GHOSTTY_CAPTURE_DIR").unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn external_url_rejects_non_http_schemes() {
        assert!(is_safe_external_url("https://modrinth.com"));
        assert!(is_safe_external_url("http://localhost:8080"));
        assert!(!is_safe_external_url("file:///etc/passwd"));
        assert!(!is_safe_external_url("javascript:alert(1)"));
    }

    #[test]
    fn list_directory_json_filters_extensions_and_dotfiles() {
        let tmp = std::env::temp_dir().join(format!("ghostty_shell_test_{}", std::process::id()));
        fs::create_dir_all(tmp.join("sub")).unwrap();
        fs::write(tmp.join(".hidden.jar"), b"x").unwrap();
        fs::write(tmp.join("mod.jar"), b"123").unwrap();
        fs::write(tmp.join("notes.txt"), b"123").unwrap();

        let json_str = list_directory_json(&tmp.to_string_lossy(), "jar");
        let parsed: serde_json::Value = serde_json::from_str(&json_str).unwrap();
        let names: Vec<&str> = parsed["entries"]
            .as_array()
            .unwrap()
            .iter()
            .map(|e| e["name"].as_str().unwrap())
            .collect();
        assert_eq!(names, vec!["sub", "mod.jar"]);

        let _ = fs::remove_dir_all(&tmp);
    }
}
