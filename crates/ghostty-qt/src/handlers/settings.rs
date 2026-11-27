use crate::bridge::util::{
    is_english_locale, save_theme_settings, set_lang_en, tr_bi, ThemeSettingsPayload,
};
use ghostty_core::discord::DiscordRpcManager;
use ghostty_core::launcher::LauncherManager;

pub struct GlobalSettingsInput<'a> {
    pub min_ram_mb: i32,
    pub max_ram_mb: i32,
    pub java_path: &'a str,
    pub jvm_args: &'a str,
    pub concurrent_downloads: i32,
    pub close_on_launch: &'a str,
    pub discord_enabled: bool,
    pub discord_details: &'a str,
    pub discord_state: &'a str,
}

pub fn save_global_settings(input: GlobalSettingsInput<'_>) -> (String, String, String, String) {
    let mut cfg = LauncherManager::load_config().unwrap_or_default();
    cfg.min_ram_mb = input.min_ram_mb.max(512) as u64;
    cfg.max_ram_mb = input.max_ram_mb.max(1024) as u64;
    let clean_java = input.java_path.trim().to_string();
    cfg.java_path = if clean_java.is_empty() {
        "java".to_string()
    } else {
        clean_java
    };
    cfg.custom_jvm_args = input.jvm_args.to_string();
    cfg.max_concurrent_downloads = input.concurrent_downloads.clamp(2, 32) as u32;
    let close_mode = input.close_on_launch.trim().to_string();
    if !close_mode.is_empty() {
        cfg.close_on_launch = close_mode;
    }
    cfg.enable_discord_rpc = input.discord_enabled;
    cfg.discord_Rpc_details = input.discord_details.to_string();
    cfg.discord_Rpc_state = input.discord_state.to_string();

    let _ = LauncherManager::save_config(&cfg);
    DiscordRpcManager::update_presence(
        cfg.enable_discord_rpc,
        &cfg.discord_Rpc_details,
        &cfg.discord_Rpc_state,
    );
    let cfg_json = serde_json::to_string(&cfg).unwrap_or_else(|_| "{}".to_string());
    (
        cfg_json,
        "success".to_string(),
        tr_bi("Ajustes globales guardados", "Global settings saved").to_string(),
        tr_bi(
            "Preferencias del sistema y Discord RPC sincronizadas.",
            "System preferences and Discord RPC synchronized.",
        )
        .to_string(),
    )
}

pub fn parse_and_save_theme_settings(raw_json: &str) -> Option<String> {
    let parsed = serde_json::from_str::<ThemeSettingsPayload>(raw_json).ok()?;
    set_lang_en(is_english_locale(&parsed.language));
    save_theme_settings(&parsed);
    Some(serde_json::to_string(&parsed).unwrap_or_else(|_| raw_json.to_string()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_theme_settings_updates_language_and_defaults_missing_fields() {
        let partial = r#"{"preset":"cobalt","language":"en"}"#;
        let out = parse_and_save_theme_settings(partial).unwrap();
        let parsed: ThemeSettingsPayload = serde_json::from_str(&out).unwrap();
        assert_eq!(parsed.preset, "cobalt");
        assert_eq!(parsed.language, "en");
        assert_eq!(parsed.uiScale, 1.0);
        set_lang_en(false);
    }

    #[test]
    fn parse_theme_settings_rejects_invalid_json() {
        assert!(parse_and_save_theme_settings("{bad-json").is_none());
    }
}
