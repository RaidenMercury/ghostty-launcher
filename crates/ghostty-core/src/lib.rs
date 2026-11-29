pub mod accounts;
pub mod capes;
pub mod curseforge;
pub mod diagnostics;
pub mod discord;
pub mod engine;
pub mod events;
pub mod export;
pub mod forge;
pub mod game;
pub mod horizon;
pub mod instances;
pub mod java;
pub mod launcher;
pub mod models;
pub mod modpack;
pub mod modrinth;
pub mod presets;
pub mod security;
pub mod thumbnails;
pub mod updater;
pub mod versions;
pub mod worlds;

use std::sync::OnceLock;
use std::time::Duration;

/// Shared pooled HTTP client (single TLS root store + HTTP/2 connection reuse across modules).
pub fn shared_http_client() -> Result<reqwest::Client, String> {
    static CLIENT: OnceLock<reqwest::Client> = OnceLock::new();
    Ok(CLIENT
        .get_or_init(|| {
            reqwest::Client::builder()
                .user_agent("GhosttyLauncher/0.1.2 (https://github.com/ghostty-launcher)")
                .connect_timeout(Duration::from_secs(15))
                .pool_max_idle_per_host(6)
                .build()
                .unwrap_or_else(|_| reqwest::Client::new())
        })
        .clone())
}
