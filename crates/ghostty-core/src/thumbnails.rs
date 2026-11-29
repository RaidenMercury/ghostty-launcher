use crate::launcher::LauncherManager;
use crate::security::{atomic_write, build_policy_http_client, send_with_backoff, validate_download_url, DownloadPolicy};
use image::imageops::FilterType;
use image::ImageFormat;
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::io::Cursor;
use std::path::PathBuf;
use std::sync::{Arc, OnceLock};
use tokio::sync::{Mutex, Notify};

const MAX_ICON_DOWNLOAD_BYTES: u64 = 4 * 1024 * 1024;
const MAX_ICON_DIMENSION: u32 = 2048;

static IN_FLIGHT: OnceLock<Mutex<HashMap<String, Arc<Notify>>>> = OnceLock::new();

fn in_flight_map() -> &'static Mutex<HashMap<String, Arc<Notify>>> {
    IN_FLIGHT.get_or_init(|| Mutex::new(HashMap::new()))
}

fn icons_cache_dir() -> Result<PathBuf, String> {
    let dir = LauncherManager::get_root_dir()?.join("caches").join("icons");
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    Ok(dir)
}

fn path_to_file_url(path: &std::path::Path) -> String {
    reqwest::Url::from_file_path(path)
        .map(|u| u.to_string())
        .unwrap_or_else(|_| format!("file://{}", path.to_string_lossy()))
}

/// Downloads and transcodes a remote thumbnail (including WebP) into a cached PNG
/// under `caches/icons/<sha256>.png`. Uses single-flight deduplication and strict
/// size/dimension caps to prevent decompression bombs.
pub async fn cache_thumbnail_as_png(raw_url: &str) -> Result<String, String> {
    let trimmed = raw_url.trim();
    if trimmed.is_empty() {
        return Err("URL vacía".to_string());
    }
    if trimmed.starts_with("file://") || trimmed.starts_with("qrc:") || trimmed.starts_with("data:") {
        return Ok(trimmed.to_string());
    }

    let policy = DownloadPolicy::public_https(MAX_ICON_DOWNLOAD_BYTES);
    let url = validate_download_url(trimmed, &policy.allowed_hosts)?;

    let mut hasher = Sha256::new();
    hasher.update(url.as_str().as_bytes());
    let key = format!("{:x}", hasher.finalize());

    let dest = icons_cache_dir()?.join(format!("{key}.png"));
    if let Ok(meta) = std::fs::metadata(&dest) {
        if meta.is_file() && meta.len() > 0 {
            return Ok(path_to_file_url(&dest));
        }
    }

    // Single-flight deduplication per icon URL
    let (notify, is_leader) = {
        let mut map = in_flight_map().lock().await;
        if let Some(existing) = map.get(&key) {
            (existing.clone(), false)
        } else {
            let n = Arc::new(Notify::new());
            map.insert(key.clone(), n.clone());
            (n, true)
        }
    };

    if !is_leader {
        notify.notified().await;
        if let Ok(meta) = std::fs::metadata(&dest) {
            if meta.is_file() && meta.len() > 0 {
                return Ok(path_to_file_url(&dest));
            }
        }
        return Err("La descarga concurrente de la miniatura falló".to_string());
    }

    let res = download_and_transcode_inner(&policy, url.as_str(), &dest).await;
    {
        let mut map = in_flight_map().lock().await;
        map.remove(&key);
    }
    notify.notify_waiters();
    res
}

async fn download_and_transcode_inner(
    policy: &DownloadPolicy,
    url: &str,
    dest: &PathBuf,
) -> Result<String, String> {
    let client = build_policy_http_client(policy)?;
    let resp = send_with_backoff(|| client.get(url)).await?;

    if !resp.status().is_success() {
        return Err(format!("HTTP {} descargando miniatura", resp.status()));
    }

    let bytes = resp
        .bytes()
        .await
        .map_err(|e| format!("Error leyendo miniatura: {e}"))?;
    if bytes.is_empty() || bytes.len() as u64 > MAX_ICON_DOWNLOAD_BYTES {
        return Err("Miniatura vacía o excede el límite de 4 MB".to_string());
    }

    let dest_owned = dest.clone();
    tokio::task::spawn_blocking(move || -> Result<(), String> {
        let reader = image::ImageReader::new(Cursor::new(&bytes))
            .with_guessed_format()
            .map_err(|e| format!("Formato de imagen no reconocido: {e}"))?;
        let (w, h) = reader
            .into_dimensions()
            .map_err(|e| format!("No se pudieron leer dimensiones de imagen: {e}"))?;
        if w == 0 || h == 0 || w > MAX_ICON_DIMENSION || h > MAX_ICON_DIMENSION {
            return Err(format!("Dimensiones de miniatura fuera de rango ({w}x{h})"));
        }

        let img = image::load_from_memory(&bytes)
            .map_err(|e| format!("Error decodificando miniatura: {e}"))?;
        let resized = if img.width() > 128 || img.height() > 128 {
            img.resize(96, 96, FilterType::Triangle)
        } else {
            img
        };

        let mut png_out = Vec::new();
        resized
            .write_to(&mut Cursor::new(&mut png_out), ImageFormat::Png)
            .map_err(|e| format!("Error codificando PNG: {e}"))?;
        atomic_write(&dest_owned, &png_out, None)
    })
    .await
    .map_err(|e| e.to_string())??;

    Ok(path_to_file_url(dest))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn transcodes_in_memory_webp_to_png() {
        let img = image::DynamicImage::new_rgba8(16, 16);
        let mut webp_buf = Vec::new();
        img.write_to(&mut Cursor::new(&mut webp_buf), ImageFormat::WebP)
            .expect("encode webp");

        let decoded = image::load_from_memory(&webp_buf).expect("decode webp");
        assert_eq!(decoded.width(), 16);
        assert_eq!(decoded.height(), 16);

        let mut png_buf = Vec::new();
        decoded
            .write_to(&mut Cursor::new(&mut png_buf), ImageFormat::Png)
            .expect("encode png");
        assert!(png_buf.starts_with(&[0x89, b'P', b'N', b'G']));
    }
}
