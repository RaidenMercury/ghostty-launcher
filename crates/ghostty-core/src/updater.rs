use serde::{Deserialize, Serialize};
use std::time::Duration;

const RELEASES_LATEST_URL: &str =
    "https://api.github.com/repos/RaidenMercury/ghostty-launcher/releases/latest";

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateInfo {
    pub available: bool,
    pub current_version: String,
    pub latest_version: String,
    pub release_url: String,
    pub download_url: Option<String>,
    pub sha256: Option<String>,
}

#[derive(Debug, Deserialize)]
struct GhAsset {
    name: String,
    browser_download_url: String,
}

#[derive(Debug, Deserialize)]
struct GhRelease {
    tag_name: String,
    html_url: String,
    #[serde(default)]
    assets: Vec<GhAsset>,
}

fn parse_semver(raw: &str) -> Option<(u64, u64, u64)> {
    let clean = raw.trim().trim_start_matches(['v', 'V']);
    let core = clean.split(['-', '+']).next()?;
    let mut parts = core.split('.');
    let major = parts.next()?.parse::<u64>().ok()?;
    let minor = parts.next().and_then(|s| s.parse().ok()).unwrap_or(0);
    let patch = parts.next().and_then(|s| s.parse().ok()).unwrap_or(0);
    Some((major, minor, patch))
}

pub fn is_newer_version(current: &str, latest: &str) -> bool {
    match (parse_semver(current), parse_semver(latest)) {
        (Some(c), Some(l)) => l > c,
        _ => false,
    }
}

fn platform_asset_suffix() -> &'static str {
    if cfg!(target_os = "windows") {
        "-setup.exe"
    } else if cfg!(target_os = "macos") {
        ".dmg"
    } else {
        ".AppImage"
    }
}

fn parse_sha256_for_asset(sums_text: &str, asset_name: &str) -> Option<String> {
    for line in sums_text.lines() {
        let mut parts = line.split_whitespace();
        let Some(hash) = parts.next() else {
            continue;
        };
        let Some(file) = parts.next() else {
            continue;
        };
        let clean_file = file.trim_start_matches('*');
        if (clean_file == asset_name || clean_file.ends_with(&format!("/{asset_name}")))
            && hash.len() == 64
            && hash.chars().all(|c| c.is_ascii_hexdigit())
        {
            return Some(hash.to_ascii_lowercase());
        }
    }
    None
}

/// Checks GitHub Releases for a newer GhosttyLauncher build and resolves the SHA-256 digest.
pub async fn check_latest_release() -> Result<UpdateInfo, String> {
    let current = env!("CARGO_PKG_VERSION").to_string();
    let client = crate::shared_http_client()?;
    let resp = client
        .get(RELEASES_LATEST_URL)
        .timeout(Duration::from_secs(10))
        .header("Accept", "application/vnd.github+json")
        .send()
        .await
        .map_err(|e| format!("No se pudo consultar releases: {e}"))?;

    if !resp.status().is_success() {
        return Err(format!("GitHub Releases HTTP {}", resp.status().as_u16()));
    }

    let rel: GhRelease = resp.json().await.map_err(|e| e.to_string())?;
    let latest = rel.tag_name.trim_start_matches(['v', 'V']).to_string();
    let available = is_newer_version(&current, &latest);

    let suffix = platform_asset_suffix();
    let matched_asset = rel.assets.iter().find(|a| a.name.ends_with(suffix));
    let download_url = matched_asset.map(|a| a.browser_download_url.clone());

    let sha256 = if let (Some(asset), Some(sums_asset)) = (
        matched_asset,
        rel.assets.iter().find(|a| a.name == "SHA256SUMS.txt"),
    ) {
        if let Ok(s_resp) = client
            .get(&sums_asset.browser_download_url)
            .timeout(Duration::from_secs(8))
            .send()
            .await
        {
            if s_resp.status().is_success() {
                s_resp
                    .text()
                    .await
                    .ok()
                    .and_then(|t| parse_sha256_for_asset(&t, &asset.name))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };

    Ok(UpdateInfo {
        available,
        current_version: current,
        latest_version: latest,
        release_url: rel.html_url,
        download_url,
        sha256,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn semver_comparison_and_sha256_parsing_work() {
        assert!(is_newer_version("0.1.2", "v0.1.3"));
        assert!(is_newer_version("0.1.2", "0.2.0"));
        assert!(!is_newer_version("0.1.2", "0.1.2"));
        assert!(!is_newer_version("0.2.0", "0.1.9"));

        let sums = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa  GhosttyLauncher-Qt_0.1.3_amd64.AppImage\n";
        assert_eq!(
            parse_sha256_for_asset(sums, "GhosttyLauncher-Qt_0.1.3_amd64.AppImage").as_deref(),
            Some("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
        );
    }
}
