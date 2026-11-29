use reqwest::Url;
use sha1::{Digest as _, Sha1};
use sha2::{Sha256, Sha512};
use std::collections::HashMap;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::net::IpAddr;
use std::path::{Component, Path, PathBuf};
use std::time::Duration;
use uuid::Uuid;

#[derive(Debug, Clone)]
pub struct ArchiveLimits {
    pub max_entries: usize,
    pub max_file_bytes: u64,
    pub max_total_bytes: u64,
}

impl Default for ArchiveLimits {
    fn default() -> Self {
        Self {
            max_entries: 25_000,
            max_file_bytes: 512 * 1024 * 1024,
            max_total_bytes: 2 * 1024 * 1024 * 1024,
        }
    }
}

#[derive(Debug, Clone)]
pub enum ExpectedHash {
    Sha1(String),
    Sha256(String),
    Sha512(String),
}

#[derive(Debug, Clone)]
pub struct DownloadPolicy {
    pub allowed_hosts: Vec<String>,
    pub max_bytes: u64,
    pub max_redirects: usize,
    pub timeout_secs: u64,
}

impl DownloadPolicy {
    pub fn allowlist(hosts: &[&str], max_bytes: u64) -> Self {
        Self {
            allowed_hosts: hosts.iter().map(|s| s.to_ascii_lowercase()).collect(),
            max_bytes,
            max_redirects: 6,
            timeout_secs: 300,
        }
    }

    pub fn public_https(max_bytes: u64) -> Self {
        Self {
            allowed_hosts: Vec::new(),
            max_bytes,
            max_redirects: 6,
            timeout_secs: 300,
        }
    }
}

/// Percent-encodes a single URL path or query component (RFC 3986 unreserved set).
pub fn url_encode(input: &str) -> String {
    let mut out = String::with_capacity(input.len() * 2);
    for b in input.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char);
            }
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

/// Validates a single path segment (no separators, no traversal, no NUL/ADS/Windows reserved names).
pub fn validate_single_segment(segment: &str) -> Result<&str, String> {
    let s = segment.trim();
    if s.is_empty()
        || s == "."
        || s == ".."
        || s.contains('/')
        || s.contains('\\')
        || s.contains('\0')
        || s.contains(':')
        || s.ends_with('.')
        || s.ends_with(' ')
    {
        return Err(format!("Segmento de ruta inválido: '{segment}'"));
    }
    let upper = s.to_ascii_uppercase();
    let stem = upper.split('.').next().unwrap_or(&upper);
    if matches!(
        stem,
        "CON"
            | "PRN"
            | "AUX"
            | "NUL"
            | "CONIN$"
            | "CONOUT$"
            | "COM1"
            | "COM2"
            | "COM3"
            | "COM4"
            | "COM5"
            | "COM6"
            | "COM7"
            | "COM8"
            | "COM9"
            | "LPT1"
            | "LPT2"
            | "LPT3"
            | "LPT4"
            | "LPT5"
            | "LPT6"
            | "LPT7"
            | "LPT8"
            | "LPT9"
    ) {
        return Err(format!("Nombre de archivo reservado no permitido: '{segment}'"));
    }
    Ok(s)
}

/// Safely joins an untrusted relative path (slash-separated) onto `base`,
/// rejecting traversal, absolute paths, backslashes, NUL, ADS (`:`), and symlink hops.
pub fn safe_join(base: &Path, untrusted_rel: &str) -> Result<PathBuf, String> {
    if untrusted_rel.is_empty() || untrusted_rel.contains('\0') || untrusted_rel.contains('\\') {
        return Err(format!("Ruta relativa inválida: '{untrusted_rel}'"));
    }
    let rel = Path::new(untrusted_rel);
    let mut out = base.to_path_buf();
    let mut depth = 0usize;

    for comp in rel.components() {
        match comp {
            Component::Normal(os_str) => {
                let s = os_str.to_string_lossy();
                validate_single_segment(&s)?;
                out.push(&*s);
                if let Ok(meta) = fs::symlink_metadata(&out) {
                    if meta.file_type().is_symlink() {
                        return Err(format!(
                            "Destino symlink no permitido en '{}'",
                            out.display()
                        ));
                    }
                }
                depth += 1;
            }
            Component::CurDir => continue,
            Component::ParentDir | Component::RootDir | Component::Prefix(_) => {
                return Err(format!(
                    "Path traversal o ruta absoluta bloqueada: '{untrusted_rel}'"
                ));
            }
        }
    }

    if depth == 0 {
        return Err("Ruta relativa vacía".to_string());
    }
    if !out.starts_with(base) {
        return Err(format!("Ruta fuera del directorio base: '{untrusted_rel}'"));
    }
    Ok(out)
}

/// Atomically writes `bytes` to `path` via a unique temp file in the same directory,
/// setting POSIX permissions (`mode`, e.g. `Some(0o600)`) on creation BEFORE writing content,
/// calling `flush()` + `sync_all()`, and renaming atomically into place.
pub fn atomic_write(path: &Path, bytes: &[u8], mode: Option<u32>) -> Result<(), String> {
    let parent = path
        .parent()
        .ok_or_else(|| format!("Ruta sin directorio padre: {}", path.display()))?;
    fs::create_dir_all(parent).map_err(|e| format!("Error creando directorio: {e}"))?;

    if let Ok(meta) = fs::symlink_metadata(path) {
        if meta.file_type().is_symlink() {
            return Err(format!(
                "Rechazada escritura atómica sobre symlink: {}",
                path.display()
            ));
        }
    }

    let file_name = path
        .file_name()
        .and_then(|s| s.to_str())
        .unwrap_or("state");
    let tmp_path = parent.join(format!(".{file_name}.tmp.{}", Uuid::new_v4()));

    let mut opts = OpenOptions::new();
    opts.write(true).create_new(true);
    #[cfg(unix)]
    if let Some(m) = mode {
        use std::os::unix::fs::OpenOptionsExt;
        opts.mode(m);
    }
    #[cfg(not(unix))]
    let _ = mode;

    let write_res = (|| -> Result<(), String> {
        let mut f = opts
            .open(&tmp_path)
            .map_err(|e| format!("Error creando archivo temporal {}: {e}", tmp_path.display()))?;
        f.write_all(bytes)
            .map_err(|e| format!("Error escribiendo archivo temporal: {e}"))?;
        f.flush()
            .map_err(|e| format!("Error en flush de archivo temporal: {e}"))?;
        f.sync_all()
            .map_err(|e| format!("Error en fsync de archivo temporal: {e}"))?;
        Ok(())
    })();

    if let Err(e) = write_res {
        let _ = fs::remove_file(&tmp_path);
        return Err(e);
    }

    #[cfg(unix)]
    if let Some(m) = mode {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(&tmp_path, fs::Permissions::from_mode(m));
    }

    if let Err(e) = fs::rename(&tmp_path, path) {
        let _ = fs::remove_file(&tmp_path);
        return Err(format!(
            "Error renombrando archivo atómico hacia {}: {e}",
            path.display()
        ));
    }
    Ok(())
}

pub fn atomic_write_json<T: serde::Serialize + ?Sized>(
    path: &Path,
    value: &T,
    mode: Option<u32>,
) -> Result<(), String> {
    let json = serde_json::to_string_pretty(value)
        .map_err(|e| format!("Error serializando JSON: {e}"))?;
    atomic_write(path, json.as_bytes(), mode)
}

fn is_non_public_ip(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(v4) => {
            v4.is_loopback()
                || v4.is_private()
                || v4.is_link_local()
                || v4.is_broadcast()
                || v4.is_unspecified()
                || v4.is_multicast()
                || (v4.octets()[0] == 100 && (v4.octets()[1] & 0b1100_0000) == 64) // CGNAT 100.64.0.0/10
        }
        IpAddr::V6(v6) => {
            v6.is_loopback()
                || v6.is_unspecified()
                || v6.is_multicast()
                || (v6.segments()[0] & 0xfe00) == 0xfc00 // ULA fc00::/7
                || (v6.segments()[0] & 0xffc0) == 0xfe80 // link-local fe80::/10
        }
    }
}

fn host_matches_allowlist(host: &str, allowed_hosts: &[String]) -> bool {
    let lower = host.to_ascii_lowercase();
    allowed_hosts.iter().any(|allowed| {
        lower == *allowed || lower.ends_with(&format!(".{allowed}"))
    })
}

/// Validates an external URL intended to be opened in the user's default browser.
/// Allows only `http`/`https` with a non-empty host, no credentials, and no control/whitespace chars.
pub fn is_safe_external_url(raw: &str) -> bool {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.chars().any(|c| c.is_control() || c.is_whitespace()) {
        return false;
    }
    let Ok(parsed) = Url::parse(trimmed) else {
        return false;
    };
    if !matches!(parsed.scheme(), "https" | "http") {
        return false;
    }
    if !parsed.username().is_empty() || parsed.password().is_some() {
        return false;
    }
    parsed.host_str().is_some_and(|h| !h.is_empty())
}

/// Validates that `raw_url` is HTTPS, contains no credentials or control characters,
/// does not target private/loopback IPs or local hostnames, and matches `allowed_hosts` when non-empty.
pub fn validate_download_url(raw_url: &str, allowed_hosts: &[String]) -> Result<Url, String> {
    if raw_url.chars().any(|c| c.is_control() || c.is_whitespace()) {
        return Err("URL de descarga contiene caracteres de control o espacios".to_string());
    }
    let parsed = Url::parse(raw_url).map_err(|e| format!("URL inválida: {e}"))?;
    if parsed.scheme() != "https" {
        return Err("Solo se permiten descargas mediante HTTPS seguro".to_string());
    }
    if !parsed.username().is_empty() || parsed.password().is_some() {
        return Err("No se permiten credenciales embebidas en URLs de descarga".to_string());
    }
    let host = parsed
        .host_str()
        .ok_or_else(|| "La URL no contiene un host válido".to_string())?
        .to_ascii_lowercase();

    if host == "localhost" || host.ends_with(".localhost") || host.ends_with(".local") || host.ends_with(".internal") {
        return Err(format!("Host local/privado bloqueado: {host}"));
    }
    if let Ok(ip) = host.trim_matches(['[', ']']).parse::<IpAddr>() {
        if is_non_public_ip(ip) {
            return Err(format!("IP privada/loopback bloqueada: {host}"));
        }
    }
    if !allowed_hosts.is_empty() && !host_matches_allowlist(&host, allowed_hosts) {
        return Err(format!("Dominio no permitido por la política de descarga: {host}"));
    }
    Ok(parsed)
}

pub fn build_policy_http_client(policy: &DownloadPolicy) -> Result<reqwest::Client, String> {
    let allowed = policy.allowed_hosts.clone();
    let max_redirects = policy.max_redirects;
    let redirect_policy = reqwest::redirect::Policy::custom(move |attempt| {
        if attempt.previous().len() >= max_redirects {
            return attempt.error("Demasiadas redirecciones HTTP");
        }
        if let Err(reason) = validate_download_url(attempt.url().as_str(), &allowed) {
            return attempt.error(reason);
        }
        attempt.follow()
    });

    reqwest::Client::builder()
        .user_agent("GhosttyLauncher/0.1.2 (https://github.com/ghostty-launcher)")
        .connect_timeout(Duration::from_secs(15))
        .timeout(Duration::from_secs(policy.timeout_secs))
        .redirect(redirect_policy)
        .build()
        .map_err(|e| format!("Error creando cliente HTTP seguro: {e}"))
}

/// Streams a download through `policy` into a sibling temp file, verifying byte cap and optional
/// cryptographic hash before atomically renaming into `dest`. Always removes temp file on error.
pub async fn download_verified_to_file(
    policy: &DownloadPolicy,
    raw_url: &str,
    expected_hash: Option<&ExpectedHash>,
    dest: &Path,
) -> Result<u64, String> {
    let parsed_url = validate_download_url(raw_url, &policy.allowed_hosts)?;
    let client = build_policy_http_client(policy)?;

    let mut res = client
        .get(parsed_url)
        .send()
        .await
        .map_err(|e| format!("Error conectando para descarga segura: {e}"))?;

    if !res.status().is_success() {
        return Err(format!("Descarga rechazada con HTTP {}", res.status()));
    }
    validate_download_url(res.url().as_str(), &policy.allowed_hosts)?;

    if let Some(cl) = res.content_length() {
        if cl > policy.max_bytes {
            return Err(format!(
                "Archivo demasiado grande ({cl} bytes > límite de {} bytes)",
                policy.max_bytes
            ));
        }
    }

    let parent = dest
        .parent()
        .ok_or_else(|| format!("Destino sin directorio padre: {}", dest.display()))?;
    fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    let fname = dest
        .file_name()
        .and_then(|s| s.to_str())
        .unwrap_or("download");
    let tmp_path = parent.join(format!(".{fname}.part.{}", Uuid::new_v4()));

    let mut sha1 = matches!(expected_hash, Some(ExpectedHash::Sha1(_))).then(Sha1::new);
    let mut sha256 = matches!(expected_hash, Some(ExpectedHash::Sha256(_))).then(Sha256::new);
    let mut sha512 = matches!(expected_hash, Some(ExpectedHash::Sha512(_))).then(Sha512::new);

    let mut total: u64 = 0;
    let stream_res: Result<(), String> = async {
        let mut out = OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&tmp_path)
            .map_err(|e| format!("Error creando temporal de descarga: {e}"))?;

        while let Some(chunk) = res
            .chunk()
            .await
            .map_err(|e| format!("Error leyendo stream de descarga: {e}"))?
        {
            total = total.saturating_add(chunk.len() as u64);
            if total > policy.max_bytes {
                return Err(format!(
                    "La descarga excedió el límite permitido ({} bytes)",
                    policy.max_bytes
                ));
            }
            out.write_all(&chunk)
                .map_err(|e| format!("Error escribiendo chunk en disco: {e}"))?;
            if let Some(h) = sha1.as_mut() {
                h.update(&chunk);
            }
            if let Some(h) = sha256.as_mut() {
                h.update(&chunk);
            }
            if let Some(h) = sha512.as_mut() {
                h.update(&chunk);
            }
        }
        out.flush().map_err(|e| e.to_string())?;
        out.sync_all().map_err(|e| e.to_string())?;
        Ok(())
    }
    .await;

    if let Err(e) = stream_res {
        let _ = fs::remove_file(&tmp_path);
        return Err(e);
    }

    if let Some(expected) = expected_hash {
        let (actual, want, algo) = match expected {
            ExpectedHash::Sha1(w) => (
                format!("{:x}", sha1.unwrap().finalize()),
                w.trim().to_ascii_lowercase(),
                "SHA-1",
            ),
            ExpectedHash::Sha256(w) => (
                format!("{:x}", sha256.unwrap().finalize()),
                w.trim().to_ascii_lowercase(),
                "SHA-256",
            ),
            ExpectedHash::Sha512(w) => (
                format!("{:x}", sha512.unwrap().finalize()),
                w.trim().to_ascii_lowercase(),
                "SHA-512",
            ),
        };
        if !want.is_empty() && actual != want {
            let _ = fs::remove_file(&tmp_path);
            return Err(format!(
                "Integridad {algo} inválida (esperado {want}, obtenido {actual})"
            ));
        }
    }

    if let Err(e) = fs::rename(&tmp_path, dest) {
        let _ = fs::remove_file(&tmp_path);
        return Err(format!("Error moviendo descarga verificada: {e}"));
    }
    Ok(total)
}

/// Safely extracts a ZIP archive rejecting symlinks, traversal, and decompressed size bombs.
pub fn extract_zip_secure(
    archive_path: &Path,
    dest_dir: &Path,
    limits: &ArchiveLimits,
) -> Result<u64, String> {
    let file = File::open(archive_path).map_err(|e| format!("No se pudo abrir ZIP: {e}"))?;
    let mut archive =
        zip::ZipArchive::new(file).map_err(|e| format!("ZIP inválido o corrupto: {e}"))?;

    if archive.len() > limits.max_entries {
        return Err(format!(
            "El archivo ZIP supera el límite de {} entradas",
            limits.max_entries
        ));
    }

    fs::create_dir_all(dest_dir).map_err(|e| e.to_string())?;
    let mut total_written: u64 = 0;

    for i in 0..archive.len() {
        let entry = archive
            .by_index(i)
            .map_err(|e| format!("Entrada ZIP corrupta (#{i}): {e}"))?;

        if let Some(mode) = entry.unix_mode() {
            if (mode & 0o170000) == 0o120000 {
                return Err(format!(
                    "Symlink bloqueado dentro del ZIP: {}",
                    entry.name()
                ));
            }
        }

        let raw_name = entry.name().to_string();
        if raw_name.ends_with('/') {
            let clean = raw_name.trim_end_matches('/');
            if !clean.is_empty() {
                let target_dir = safe_join(dest_dir, clean)?;
                fs::create_dir_all(&target_dir).map_err(|e| e.to_string())?;
            }
            continue;
        }

        let target_path = safe_join(dest_dir, &raw_name)?;
        if let Some(parent) = target_path.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }

        let remaining = limits.max_total_bytes.saturating_sub(total_written);
        let entry_cap = limits.max_file_bytes.min(remaining);

        let mut limited = entry.take(entry_cap.saturating_add(1));
        let mut out = File::create(&target_path).map_err(|e| e.to_string())?;
        let written = std::io::copy(&mut limited, &mut out).map_err(|e| e.to_string())?;
        if written > entry_cap {
            let _ = fs::remove_file(&target_path);
            return Err(format!(
                "Archivo '{}' excede el límite seguro de descompresión",
                raw_name
            ));
        }
        total_written = total_written.saturating_add(written);
    }

    Ok(total_written)
}

/// Safely extracts a `.tar.gz` archive rejecting symlinks/hardlinks/special files and size bombs.
pub fn extract_tar_gz_secure(
    archive_path: &Path,
    dest_dir: &Path,
    limits: &ArchiveLimits,
) -> Result<u64, String> {
    let file = File::open(archive_path).map_err(|e| format!("No se pudo abrir tar.gz: {e}"))?;
    let gz = flate2::read::GzDecoder::new(file);
    let mut tar = tar::Archive::new(gz);

    fs::create_dir_all(dest_dir).map_err(|e| e.to_string())?;
    let mut entries_seen: usize = 0;
    let mut total_written: u64 = 0;

    let iter = tar
        .entries()
        .map_err(|e| format!("Archivo tar.gz inválido: {e}"))?;
    for entry_res in iter {
        entries_seen += 1;
        if entries_seen > limits.max_entries {
            return Err(format!(
                "El archivo tar.gz supera el límite de {} entradas",
                limits.max_entries
            ));
        }
        let entry = entry_res.map_err(|e| format!("Entrada tar corrupta: {e}"))?;
        let etype = entry.header().entry_type();

        if etype.is_symlink() || etype.is_hard_link() {
            return Err("Symlinks o hardlinks bloqueados en archivo tar.gz".to_string());
        }
        if !(etype.is_file() || etype.is_dir()) {
            continue;
        }

        let rel_path = entry
            .path()
            .map_err(|e| format!("Ruta tar inválida: {e}"))?
            .to_string_lossy()
            .to_string();
        let trimmed = rel_path.trim_end_matches('/');
        if trimmed.is_empty() || trimmed == "." {
            continue;
        }
        let target_path = safe_join(dest_dir, trimmed)?;

        if etype.is_dir() {
            fs::create_dir_all(&target_path).map_err(|e| e.to_string())?;
            continue;
        }

        if let Some(parent) = target_path.parent() {
            fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }

        let remaining = limits.max_total_bytes.saturating_sub(total_written);
        let entry_cap = limits.max_file_bytes.min(remaining);
        let mut mode_opt: Option<u32> = None;
        #[cfg(unix)]
        if let Ok(m) = entry.header().mode() {
            mode_opt = Some(m & 0o755);
        }

        let mut limited = entry.take(entry_cap.saturating_add(1));
        let mut out = File::create(&target_path).map_err(|e| e.to_string())?;
        let written = std::io::copy(&mut limited, &mut out).map_err(|e| e.to_string())?;
        if written > entry_cap {
            let _ = fs::remove_file(&target_path);
            return Err(format!(
                "Archivo '{trimmed}' excede el límite seguro de descompresión"
            ));
        }
        #[cfg(unix)]
        if let Some(m) = mode_opt {
            use std::os::unix::fs::PermissionsExt;
            let _ = fs::set_permissions(&target_path, fs::Permissions::from_mode(m));
        }
        total_written = total_written.saturating_add(written);
    }

    Ok(total_written)
}

/// Filters dangerous environment variable overrides from instance configurations
/// before passing them to child Java / Horizon processes.
pub fn filter_safe_launch_env(raw: &HashMap<String, String>) -> Vec<(String, String)> {
    raw.iter()
        .filter(|(k, _)| {
            let upper = k.trim().to_ascii_uppercase();
            !upper.is_empty()
                && !upper.starts_with("LD_")
                && !upper.starts_with("DYLD_")
                && !matches!(
                    upper.as_str(),
                    "PATH"
                        | "IFS"
                        | "ENV"
                        | "BASH_ENV"
                        | "PROMPT_COMMAND"
                        | "JAVA_TOOL_OPTIONS"
                        | "_JAVA_OPTIONS"
                        | "JDK_JAVA_OPTIONS"
                )
        })
        .map(|(k, v)| (k.clone(), v.clone()))
        .collect()
}

/// Sends an HTTP request built by `build_req` with bounded exponential backoff
/// on `429 Too Many Requests` (honoring `Retry-After` up to 10s) and `502`/`503`.
pub async fn send_with_backoff<F>(build_req: F) -> Result<reqwest::Response, String>
where
    F: Fn() -> reqwest::RequestBuilder,
{
    const MAX_ATTEMPTS: usize = 3;
    let mut attempt = 0;
    loop {
        attempt += 1;
        let resp = build_req()
            .send()
            .await
            .map_err(|e| format!("Error de red: {e}"))?;
        let status = resp.status();
        if (status == reqwest::StatusCode::TOO_MANY_REQUESTS
            || status == reqwest::StatusCode::SERVICE_UNAVAILABLE
            || status == reqwest::StatusCode::BAD_GATEWAY)
            && attempt < MAX_ATTEMPTS
        {
            let retry_after_secs = resp
                .headers()
                .get(reqwest::header::RETRY_AFTER)
                .and_then(|v| v.to_str().ok())
                .and_then(|s| s.trim().parse::<u64>().ok())
                .unwrap_or((1u64 << attempt).min(8))
                .clamp(1, 10);
            tokio::time::sleep(Duration::from_secs(retry_after_secs)).await;
            continue;
        }
        return Ok(resp);
    }
}

/// Acquires an exclusive per-instance async mutex to prevent launching while
/// mods/presets are being modified, or vice-versa.
pub async fn acquire_instance_lock(
    instance_id: &str,
) -> tokio::sync::OwnedMutexGuard<()> {
    static LOCKS: std::sync::OnceLock<
        std::sync::Mutex<HashMap<String, std::sync::Arc<tokio::sync::Mutex<()>>>>,
    > = std::sync::OnceLock::new();
    let map_lock = LOCKS.get_or_init(|| std::sync::Mutex::new(HashMap::new()));
    let mutex = {
        let mut map = map_lock.lock().unwrap_or_else(|e| e.into_inner());
        map.entry(instance_id.to_string())
            .or_insert_with(|| std::sync::Arc::new(tokio::sync::Mutex::new(())))
            .clone()
    };
    mutex.lock_owned().await
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn safe_join_blocks_traversal_abs_and_ads() {
        let base = Path::new("/tmp/ghostty_safe_join_base");
        assert!(safe_join(base, "../etc/passwd").is_err());
        assert!(safe_join(base, "/etc/passwd").is_err());
        assert!(safe_join(base, "mods\\evil.jar").is_err());
        assert!(safe_join(base, "mods/foo:bar.jar").is_err());
        assert!(safe_join(base, "CON.jar").is_err());
        assert_eq!(
            safe_join(base, "mods/sodium-1.0.jar").unwrap(),
            base.join("mods").join("sodium-1.0.jar")
        );
    }

    #[test]
    fn validate_download_url_blocks_http_private_ips_and_unlisted_hosts() {
        let cf_hosts = vec!["edge.forgecdn.net".to_string()];
        assert!(validate_download_url("https://edge.forgecdn.net/files/1/2/mod.jar", &cf_hosts).is_ok());
        assert!(validate_download_url("http://edge.forgecdn.net/files/1/2/mod.jar", &cf_hosts).is_err());
        assert!(validate_download_url("https://evil.example.com/mod.jar", &cf_hosts).is_err());
        assert!(validate_download_url("https://127.0.0.1/secret", &[]).is_err());
        assert!(validate_download_url("https://169.254.169.254/latest/meta-data/", &[]).is_err());
        assert!(validate_download_url("https://localhost/admin", &[]).is_err());
        assert!(validate_download_url("https://user:pass@cdn.modrinth.com/a.jar", &[]).is_err());
        assert!(validate_download_url("https://cdn.modrinth.com/a.jar\n", &[]).is_err());
    }

    #[test]
    fn filter_safe_launch_env_strips_preload_and_jvm_injection_vars() {
        let mut env = HashMap::new();
        env.insert("LD_PRELOAD".to_string(), "/tmp/evil.so".to_string());
        env.insert("DYLD_INSERT_LIBRARIES".to_string(), "/tmp/evil.dylib".to_string());
        env.insert("JAVA_TOOL_OPTIONS".to_string(), "-javaagent:x.jar".to_string());
        env.insert("PATH".to_string(), "/tmp/fakebin".to_string());
        env.insert("__GL_THREADED_OPTIMIZATIONS".to_string(), "1".to_string());

        let filtered = filter_safe_launch_env(&env);
        assert_eq!(filtered.len(), 1);
        assert_eq!(filtered[0].0, "__GL_THREADED_OPTIMIZATIONS");
    }

    #[test]
    fn atomic_write_persists_content_cleanly() {
        let dir = std::env::temp_dir().join(format!("ghostty_atomic_{}", Uuid::new_v4()));
        let file = dir.join("state.json");
        atomic_write(&file, br#"{"ok":true}"#, Some(0o600)).unwrap();
        assert_eq!(fs::read_to_string(&file).unwrap(), r#"{"ok":true}"#);
        let _ = fs::remove_dir_all(&dir);
    }
}
