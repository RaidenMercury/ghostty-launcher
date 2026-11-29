//! Descarga de JRE de Eclipse Temurin (Adoptium) verificados por SHA-256.
//!
//! Se instalan en `<data>/runtimes/<paquete>/` y se devuelve el binario ya sondeado,
//! para que Ajustes pueda seleccionarlo sin reiniciar.

use std::fs;
use std::io::Write;
use std::path::Path;

use sha2::{Digest, Sha256};

use crate::engine::GameEngine;
use crate::events::EventSink;
use crate::java::{find_java_binary, JavaDetector};
use crate::launcher::LauncherManager;
use crate::models::SystemJavaInfo;

/// Versiones mayores que Adoptium publica hoy (para el selector de Ajustes).
pub async fn available_releases() -> Result<Vec<u32>, String> {
    let client = crate::shared_http_client()?;

    let info: serde_json::Value = client
        .get("https://api.adoptium.net/v3/info/available_releases")
        .timeout(std::time::Duration::from_secs(15))
        .send()
        .await
        .map_err(|e| format!("No se pudo consultar Adoptium: {e}"))?
        .json()
        .await
        .map_err(|e| format!("Respuesta de Adoptium ilegible: {e}"))?;

    let mut releases: Vec<u32> = info
        .get("available_releases")
        .and_then(|v| v.as_array())
        .map(|arr| {
            arr.iter()
                .filter_map(|v| v.as_u64())
                .map(|v| v as u32)
                .collect()
        })
        .unwrap_or_default();

    if releases.is_empty() {
        return Err("Adoptium no devolvió versiones disponibles".to_string());
    }
    releases.sort_unstable();
    Ok(releases)
}

pub async fn install(major: u32) -> Result<SystemJavaInfo, String> {
    install_kind(major, "jre", None).await
}

pub async fn install_jdk(major: u32) -> Result<SystemJavaInfo, String> {
    install_kind(major, "jdk", None).await
}

pub async fn install_jdk_with_progress(
    major: u32,
    app: Option<&dyn EventSink>,
) -> Result<SystemJavaInfo, String> {
    install_kind(major, "jdk", app).await
}

async fn install_kind(
    major: u32,
    image_type: &str,
    app: Option<&dyn EventSink>,
) -> Result<SystemJavaInfo, String> {
    let os = if cfg!(windows) {
        "windows"
    } else if cfg!(target_os = "macos") {
        "mac"
    } else {
        "linux"
    };
    let arch = if cfg!(target_arch = "aarch64") {
        "aarch64"
    } else {
        "x64"
    };

    let api = format!(
        "https://api.adoptium.net/v3/assets/latest/{major}/hotspot\
         ?architecture={arch}&image_type={image_type}&os={os}&vendor=eclipse"
    );
    let client = crate::shared_http_client()?;

    let assets: serde_json::Value = client
        .get(&api)
        .timeout(std::time::Duration::from_secs(30))
        .send()
        .await
        .map_err(|e| format!("No se pudo consultar Adoptium: {e}"))?
        .json()
        .await
        .map_err(|e| format!("Respuesta de Adoptium ilegible: {e}"))?;

    let package = assets
        .get(0)
        .and_then(|a| a.get("binary"))
        .and_then(|b| b.get("package"))
        .ok_or("Adoptium no devolvió paquetes para esta plataforma")?;

    let link = package
        .get("link")
        .and_then(|v| v.as_str())
        .ok_or("Paquete sin URL de descarga")?;
    crate::security::validate_download_url(link, &[])?;
    let checksum = package
        .get("checksum")
        .and_then(|v| v.as_str())
        .ok_or("Paquete sin checksum")?
        .to_lowercase();
    let raw_name = package
        .get("name")
        .and_then(|v| v.as_str())
        .ok_or("Paquete sin nombre")?;
    let name = crate::security::validate_single_segment(raw_name)?;

    let mut dl_policy = crate::security::DownloadPolicy::public_https(1024 * 1024 * 1024);
    dl_policy.timeout_secs = 600;
    let dl_client = crate::security::build_policy_http_client(&dl_policy)?;

    let root = LauncherManager::get_root_dir()?.join("runtimes");
    fs::create_dir_all(&root).map_err(|e| e.to_string())?;

    let archive = root.join(format!(".download-{name}"));
    let _ = fs::remove_file(&archive);
    if let Err(err) = download_verified(&dl_client, link, &archive, &checksum, major, app).await {
        let _ = fs::remove_file(&archive);
        return Err(err);
    }

    if let Some(sink) = app {
        GameEngine::emit_progress(
            sink,
            &format!("Extrayendo Java JDK {major}"),
            98,
            100,
            "Descomprimiendo archivos y validando javac",
        );
    }
    let dest = root.join(stem(name));
    if dest.exists() {
        fs::remove_dir_all(&dest).map_err(|e| e.to_string())?;
    }
    fs::create_dir_all(&dest).map_err(|e| e.to_string())?;
    if let Err(err) = extract(&archive, &dest, name) {
        let _ = fs::remove_file(&archive);
        let _ = fs::remove_dir_all(&dest);
        return Err(err);
    }
    let _ = fs::remove_file(&archive);

    let binary = find_java_binary(&dest, 6).ok_or("El paquete no contiene bin/java")?;
    make_executable(&binary)?;

    JavaDetector::probe(&binary).ok_or_else(|| {
        format!(
            "Java se instaló en {} pero no respondió a -version",
            binary.display()
        )
    })
}

async fn download_verified(
    client: &reqwest::Client,
    url: &str,
    dest: &Path,
    expected_sha256: &str,
    major: u32,
    app: Option<&dyn EventSink>,
) -> Result<(), String> {
    let mut response = client
        .get(url)
        .send()
        .await
        .map_err(|e| format!("Fallo de red descargando Java: {e}"))?;
    if !response.status().is_success() {
        return Err(format!("HTTP {} descargando Java", response.status()));
    }
    crate::security::validate_download_url(response.url().as_str(), &[])?;

    let total_bytes = response.content_length().unwrap_or(0);
    let mut downloaded_bytes: u64 = 0;
    let mut last_pct: usize = 0;

    if let Some(sink) = app {
        GameEngine::emit_progress(
            sink,
            &format!("Descargando Java JDK {major}"),
            2,
            100,
            "Conectado con Eclipse Adoptium...",
        );
    }

    let mut file = fs::File::create(dest).map_err(|e| e.to_string())?;
    let mut hasher = Sha256::new();
    while let Some(chunk) = response
        .chunk()
        .await
        .map_err(|e| format!("Descarga interrumpida: {e}"))?
    {
        hasher.update(&chunk);
        file.write_all(&chunk).map_err(|e| e.to_string())?;
        downloaded_bytes = downloaded_bytes.saturating_add(chunk.len() as u64);

        if let Some(sink) = app {
            let pct = if total_bytes > 0 {
                ((downloaded_bytes as f64 / total_bytes as f64) * 95.0)
                    .round()
                    .clamp(2.0, 95.0) as usize
            } else {
                50
            };
            if pct != last_pct && (pct >= last_pct + 2 || total_bytes == 0) {
                last_pct = pct;
                let dl_mb = downloaded_bytes as f64 / (1024.0 * 1024.0);
                let detail = if total_bytes > 0 {
                    format!("{:.1} MB / {:.1} MB", dl_mb, total_bytes as f64 / (1024.0 * 1024.0))
                } else {
                    format!("{:.1} MB descargados", dl_mb)
                };
                GameEngine::emit_progress(
                    sink,
                    &format!("Descargando Java JDK {major}"),
                    pct,
                    100,
                    &detail,
                );
            }
        }
    }
    file.flush().map_err(|e| e.to_string())?;

    let digest = format!("{:x}", hasher.finalize());
    if digest != expected_sha256 {
        let _ = fs::remove_file(dest);
        return Err(format!(
            "Checksum inválido (esperado {expected_sha256}, obtenido {digest}). Descarga descartada."
        ));
    }
    Ok(())
}

pub(crate) fn extract(archive: &Path, dest: &Path, name: &str) -> Result<(), String> {
    let limits = crate::security::ArchiveLimits::default();
    if name.ends_with(".zip") {
        crate::security::extract_zip_secure(archive, dest, &limits).map(|_| ())
    } else {
        crate::security::extract_tar_gz_secure(archive, dest, &limits).map(|_| ())
    }
}

pub(crate) fn stem(name: &str) -> String {
    let s = name.strip_suffix(".tar.gz").unwrap_or(name);
    s.strip_suffix(".zip").unwrap_or(s).to_string()
}

pub(crate) fn make_executable(path: &Path) -> Result<(), String> {
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(path, fs::Permissions::from_mode(0o755)).map_err(|e| e.to_string())?;
    }
    let _ = path;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::stem;

    #[test]
    fn strips_archive_extensions() {
        assert_eq!(
            stem("OpenJDK21U-jre_x64_linux_hotspot_21.0.13_9.tar.gz"),
            "OpenJDK21U-jre_x64_linux_hotspot_21.0.13_9"
        );
        assert_eq!(stem("OpenJDK21U-jre_x64_windows_hotspot.zip"), "OpenJDK21U-jre_x64_windows_hotspot");
    }
}
