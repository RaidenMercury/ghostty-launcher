use ghostty_core::launcher::LauncherManager;
use serde::{Deserialize, Serialize};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::OnceLock;

static UI_LANG_EN: AtomicBool = AtomicBool::new(false);

pub(crate) fn is_english_locale(lang: &str) -> bool {
    lang.trim().to_ascii_lowercase().starts_with("en")
}

pub(crate) fn is_en() -> bool {
    UI_LANG_EN.load(Ordering::Acquire)
}

pub(crate) fn set_lang_en(en: bool) {
    UI_LANG_EN.store(en, Ordering::Release);
}

pub(crate) fn tr_bi<'a>(es: &'a str, en: &'a str) -> &'a str {
    if is_en() {
        en
    } else {
        es
    }
}

pub(crate) fn shared_runtime() -> &'static tokio::runtime::Runtime {
    static RT: OnceLock<tokio::runtime::Runtime> = OnceLock::new();
    RT.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(4)
            .enable_all()
            .build()
            .expect("Failed to initialize shared Tokio runtime")
    })
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
#[allow(non_snake_case)]
pub struct ThemeSettingsPayload {
    pub preset: String,
    pub accentColor: String,
    pub uiFont: String,
    pub customFontFamily: String,
    pub backdropMode: String,
    pub motionMode: String,
    pub ambientArtworkEnabled: bool,
    pub particlesEnabled: bool,
    pub particlesIdleEnabled: bool,
    pub particlePack: String,
    pub particleDensity: String,
    pub launchBurstEnabled: bool,
    pub uiScale: f64,
    pub language: String,
}

impl Default for ThemeSettingsPayload {
    fn default() -> Self {
        Self {
            preset: "obsidian".to_string(),
            accentColor: "#10b981".to_string(),
            uiFont: "sans".to_string(),
            customFontFamily: String::new(),
            backdropMode: "auto".to_string(),
            motionMode: "fluid".to_string(),
            ambientArtworkEnabled: true,
            particlesEnabled: true,
            particlesIdleEnabled: true,
            particlePack: "cherry".to_string(),
            particleDensity: "vivid".to_string(),
            launchBurstEnabled: true,
            uiScale: 1.0,
            language: "es".to_string(),
        }
    }
}

pub(crate) fn encode_base64(bytes: &[u8]) -> String {
    const TABLE: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(TABLE[((triple >> 18) & 0x3F) as usize] as char);
        out.push(TABLE[((triple >> 12) & 0x3F) as usize] as char);
        out.push(if chunk.len() > 1 {
            TABLE[((triple >> 6) & 0x3F) as usize] as char
        } else {
            '='
        });
        out.push(if chunk.len() > 2 {
            TABLE[(triple & 0x3F) as usize] as char
        } else {
            '='
        });
    }
    out
}

pub(crate) fn percent_decode(input: &str) -> String {
    let bytes = input.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            if let (Some(h), Some(l)) = (
                (bytes[i + 1] as char).to_digit(16),
                (bytes[i + 2] as char).to_digit(16),
            ) {
                out.push(((h << 4) | l) as u8);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

pub(crate) fn clean_file_url(raw: &str) -> PathBuf {
    let trimmed = raw.trim();
    if let Some(stripped) = trimmed.strip_prefix("file://") {
        let decoded = percent_decode(stripped);
        #[cfg(windows)]
        {
            let b = decoded.as_bytes();
            if b.len() >= 3 && b[0] == b'/' && b[1].is_ascii_alphabetic() && b[2] == b':' {
                return PathBuf::from(&decoded[1..]);
            }
        }
        PathBuf::from(decoded)
    } else {
        PathBuf::from(trimmed)
    }
}

/// Spawns the OS default opener without invoking a shell, outside the AppImage library env,
/// and reaps the child in a short background thread so no `<defunct>` zombies accumulate.
pub(crate) fn spawn_host_open(target: &str) {
    let target_owned = target.to_string();
    std::thread::spawn(move || {
        #[cfg(target_os = "windows")]
        let attempt = if target_owned.starts_with("http://") || target_owned.starts_with("https://")
        {
            Command::new("rundll32")
                .args(["url.dll,FileProtocolHandler", &target_owned])
                .spawn()
        } else {
            Command::new("explorer").arg(&target_owned).spawn()
        };
        #[cfg(target_os = "macos")]
        let attempt = Command::new("open").args(["--", &target_owned]).spawn();
        #[cfg(all(unix, not(target_os = "macos")))]
        let attempt = {
            let mut cmd = Command::new("xdg-open");
            cmd.args(["--", &target_owned])
                .env_remove("LD_LIBRARY_PATH")
                .env_remove("QT_PLUGIN_PATH")
                .env_remove("QML2_IMPORT_PATH")
                .env_remove("QML_IMPORT_PATH")
                .env_remove("QT_QPA_PLATFORM")
                .env_remove("QT_QPA_PLATFORMTHEME");
            match cmd.spawn() {
                Ok(c) => Ok(c),
                Err(_) => {
                    let mut gio = Command::new("gio");
                    gio.args(["open", "--", &target_owned])
                        .env_remove("LD_LIBRARY_PATH")
                        .env_remove("QT_PLUGIN_PATH")
                        .env_remove("QML2_IMPORT_PATH")
                        .env_remove("QML_IMPORT_PATH")
                        .env_remove("QT_QPA_PLATFORM")
                        .env_remove("QT_QPA_PLATFORMTHEME");
                    gio.spawn()
                }
            }
        };
        if let Ok(mut child) = attempt {
            let _ = child.wait();
        }
    });
}

pub(crate) fn theme_settings_path() -> Result<PathBuf, String> {
    Ok(LauncherManager::get_root_dir()?.join("theme_settings.json"))
}

pub(crate) fn load_theme_settings() -> ThemeSettingsPayload {
    if let Ok(path) = theme_settings_path() {
        if let Ok(text) = fs::read_to_string(path) {
            if let Ok(parsed) = serde_json::from_str::<ThemeSettingsPayload>(&text) {
                return parsed;
            }
        }
    }
    ThemeSettingsPayload::default()
}

pub(crate) fn save_theme_settings(payload: &ThemeSettingsPayload) {
    if let Ok(path) = theme_settings_path() {
        let _ = ghostty_core::security::atomic_write_json(&path, payload, None);
    }
}

pub(crate) fn dir_size_bytes(path: &Path) -> u64 {
    let mut sum = 0u64;
    if let Ok(entries) = fs::read_dir(path) {
        for entry in entries.flatten() {
            let p = entry.path();
            if p.is_dir() {
                sum = sum.saturating_add(dir_size_bytes(&p));
            } else if let Ok(meta) = entry.metadata() {
                sum = sum.saturating_add(meta.len());
            }
        }
    }
    sum
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn percent_decode_and_clean_file_url_handle_spaces() {
        assert_eq!(
            clean_file_url("file:///home/user/My%20Modpack%20v1.mrpack"),
            PathBuf::from("/home/user/My Modpack v1.mrpack")
        );
        assert_eq!(
            clean_file_url("  /tmp/plain.jar  "),
            PathBuf::from("/tmp/plain.jar")
        );
    }

    #[test]
    fn encode_base64_matches_rfc4648() {
        assert_eq!(encode_base64(b"Man"), "TWFu");
        assert_eq!(encode_base64(b"Ma"), "TWE=");
        assert_eq!(encode_base64(b"M"), "TQ==");
    }

    #[test]
    fn locale_detection_is_case_insensitive() {
        assert!(is_english_locale("en-US"));
        assert!(is_english_locale("EN"));
        assert!(!is_english_locale("es-AR"));
    }
}
