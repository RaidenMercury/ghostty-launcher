//! Motores de diagnóstico locales para GhosttyLauncher:
//! 1. Analizador de crashes/logs JVM con correlación de versión/loader y soluciones seguras.
//! 2. Auditor rápido de mods (lectura de cabeceras ZIP, Jar-in-Jar, `provides`, duplicados y dependencias).

use crate::instances::InstanceManager;
use crate::java::JavaDetector;
use crate::launcher::LauncherManager;
use crate::modrinth::{load_pinned_keys, normalize_pin_key};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::{HashMap, HashSet};
use std::fs::{self, File};
use std::io::Read;
use std::path::Path;
use zip::ZipArchive;

const MAX_LOG_READ_BYTES: u64 = 512 * 1024;
const MAX_METADATA_BYTES: u64 = 256 * 1024;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CrashDiagnosis {
    pub id: String,
    pub score: u32,
    pub severity: String, // "critical" | "warning" | "info"
    pub title: String,
    pub summary: String,
    pub evidence: String,
    pub action_kind: String, // "switch_java" | "install_java" | "bump_ram_capped" | "open_mods" | "none"
    pub action_label: Option<String>,
    pub action_payload: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CrashAnalysisResult {
    pub supported: bool,
    pub reason_if_unsupported: Option<String>,
    pub source_file: Option<String>,
    pub mc_version: String,
    pub loader: String,
    pub diagnoses: Vec<CrashDiagnosis>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ModAuditIssue {
    pub severity: String, // "error" | "warning" | "info"
    pub kind: String,     // "corrupt" | "duplicate" | "missing_dependency" | "loader_mismatch" | "pinned_lock"
    pub filename: String,
    pub mod_id: Option<String>,
    pub detail: String,
    pub suggestion: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ModAuditResult {
    pub supported: bool,
    pub reason_if_unsupported: Option<String>,
    pub scanned_files: usize,
    pub enabled_files: usize,
    pub pinned_count: usize,
    pub error_count: usize,
    pub warning_count: usize,
    pub issues: Vec<ModAuditIssue>,
}

#[derive(Debug, Clone)]
struct ParsedJarInfo {
    filename: String,
    enabled: bool,
    pinned: bool,
    corrupt_reason: Option<String>,
    primary_ids: Vec<String>,
    provided_ids: Vec<String>,
    required_deps: Vec<(String, String)>, // (dep_id, declared_range)
    detected_loaders: HashSet<String>,
}

pub fn analyze_instance_crash(instance_id: &str) -> Result<CrashAnalysisResult, String> {
    analyze_instance_crash_with_live(instance_id, &[])
}

/// Analiza crash-reports/latest.log y, si no hay diagnósticos o el log en disco está vacío,
/// evalúa también el buffer en vivo de `stdout`/`stderr` capturado durante la sesión.
pub fn analyze_instance_crash_with_live(
    instance_id: &str,
    live_lines: &[String],
) -> Result<CrashAnalysisResult, String> {
    let instances = LauncherManager::load_instances()?;
    let instance = instances
        .into_iter()
        .find(|i| i.id == instance_id)
        .ok_or_else(|| format!("Instancia '{instance_id}' no encontrada"))?;

    if instance.loader.eq_ignore_ascii_case("horizon") {
        return Ok(CrashAnalysisResult {
            supported: false,
            reason_if_unsupported: Some(
                "Horizon utiliza un cliente nativo en Rust; el analizador de crashes Java/JVM no aplica a esta instancia."
                    .to_string(),
            ),
            source_file: None,
            mc_version: instance.mc_version,
            loader: instance.loader,
            diagnoses: Vec::new(),
        });
    }

    let inst_dir = InstanceManager::get_instance_dir(instance_id)?;
    let (mut source_file, disk_text) = load_latest_crash_or_log(&inst_dir);
    let system_ram_mb = detect_system_ram_mb();
    let cfg = LauncherManager::load_config().unwrap_or_default();
    let current_ram_mb = instance.max_ram_mb.unwrap_or(cfg.max_ram_mb);

    let mut diagnoses = if disk_text.trim().is_empty() {
        Vec::new()
    } else {
        evaluate_crash_signatures(
            &disk_text,
            &instance.mc_version,
            &instance.loader,
            current_ram_mb as u32,
            system_ram_mb,
        )
    };

    if diagnoses.is_empty() && !live_lines.is_empty() {
        let live_text = live_lines.join("\n");
        let live_diags = evaluate_crash_signatures(
            &live_text,
            &instance.mc_version,
            &instance.loader,
            current_ram_mb as u32,
            system_ram_mb,
        );
        if !live_diags.is_empty() {
            diagnoses = live_diags;
            source_file = Some("consola en vivo (stdout/stderr)".to_string());
        } else if source_file.is_none() {
            source_file = Some("consola en vivo (stdout/stderr)".to_string());
        }
    }

    Ok(CrashAnalysisResult {
        supported: true,
        reason_if_unsupported: None,
        source_file,
        mc_version: instance.mc_version,
        loader: instance.loader,
        diagnoses,
    })
}

/// Evalúa texto de consola/stderr arbitrario sin depender de archivos persistidos en disco.
pub fn analyze_crash_text(
    mc_version: &str,
    loader: &str,
    current_ram_mb: u32,
    log_text: &str,
    source_name: &str,
) -> CrashAnalysisResult {
    let system_ram_mb = detect_system_ram_mb();
    let diagnoses = if log_text.trim().is_empty() {
        Vec::new()
    } else {
        evaluate_crash_signatures(log_text, mc_version, loader, current_ram_mb, system_ram_mb)
    };
    CrashAnalysisResult {
        supported: !loader.eq_ignore_ascii_case("horizon"),
        reason_if_unsupported: if loader.eq_ignore_ascii_case("horizon") {
            Some("Horizon utiliza un cliente nativo en Rust; el analizador JVM no aplica.".to_string())
        } else {
            None
        },
        source_file: if log_text.trim().is_empty() {
            None
        } else {
            Some(source_name.to_string())
        },
        mc_version: mc_version.to_string(),
        loader: loader.to_string(),
        diagnoses,
    }
}

pub fn audit_instance_mods(instance_id: &str) -> Result<ModAuditResult, String> {
    let instances = LauncherManager::load_instances()?;
    let instance = instances
        .into_iter()
        .find(|i| i.id == instance_id)
        .ok_or_else(|| format!("Instancia '{instance_id}' no encontrada"))?;

    if instance.loader.eq_ignore_ascii_case("horizon") {
        return Ok(ModAuditResult {
            supported: false,
            reason_if_unsupported: Some(
                "Horizon Rust no carga archivos JAR de Fabric/Forge/NeoForge."
                    .to_string(),
            ),
            scanned_files: 0,
            enabled_files: 0,
            pinned_count: 0,
            error_count: 0,
            warning_count: 0,
            issues: Vec::new(),
        });
    }

    let mods_dir = InstanceManager::content_dir(instance_id, "mods")?;
    let pins = load_pinned_keys(&mods_dir);
    let mut parsed = Vec::new();

    if let Ok(entries) = fs::read_dir(&mods_dir) {
        for entry in entries.flatten() {
            let path = entry.path();
            if !path.is_file() {
                continue;
            }
            let filename = entry.file_name().to_string_lossy().to_string();
            if !filename.ends_with(".jar") && !filename.ends_with(".jar.disabled") {
                continue;
            }
            let pinned = pins.contains(&normalize_pin_key(&filename));
            parsed.push(inspect_mod_jar(&path, &filename, pinned));
        }
    }

    Ok(evaluate_parsed_mods(&parsed, &instance.loader))
}

fn load_latest_crash_or_log(inst_dir: &Path) -> (Option<String>, String) {
    let crash_dir = inst_dir.join("crash-reports");
    if crash_dir.is_dir() {
        let mut crash_files: Vec<(std::time::SystemTime, std::path::PathBuf)> = Vec::new();
        if let Ok(entries) = fs::read_dir(&crash_dir) {
            for entry in entries.flatten() {
                let p = entry.path();
                if p.is_file() && p.extension().is_some_and(|e| e == "txt" || e == "log") {
                    let mtime = entry
                        .metadata()
                        .and_then(|m| m.modified())
                        .unwrap_or(std::time::UNIX_EPOCH);
                    crash_files.push((mtime, p));
                }
            }
        }
        crash_files.sort_by(|a, b| b.0.cmp(&a.0));
        if let Some((_, newest)) = crash_files.first() {
            if let Some(txt) = read_tail_limited(newest, MAX_LOG_READ_BYTES) {
                let rel = newest
                    .file_name()
                    .map(|n| format!("crash-reports/{}", n.to_string_lossy()))
                    .unwrap_or_else(|| "crash-reports".to_string());
                return (Some(rel), txt);
            }
        }
    }

    let latest_log = inst_dir.join("logs").join("latest.log");
    if latest_log.is_file() {
        if let Some(txt) = read_tail_limited(&latest_log, MAX_LOG_READ_BYTES) {
            return (Some("logs/latest.log".to_string()), txt);
        }
    }

    (None, String::new())
}

fn read_tail_limited(path: &Path, max_bytes: u64) -> Option<String> {
    let mut f = File::open(path).ok()?;
    let len = f.metadata().ok()?.len();
    use std::io::{Seek, SeekFrom};
    if len > max_bytes {
        let _ = f.seek(SeekFrom::Start(len - max_bytes));
    }
    let mut buf = Vec::with_capacity(len.min(max_bytes) as usize);
    f.read_to_end(&mut buf).ok()?;
    Some(String::from_utf8_lossy(&buf).into_owned())
}

fn detect_system_ram_mb() -> u32 {
    #[cfg(target_os = "linux")]
    {
        if let Ok(meminfo) = fs::read_to_string("/proc/meminfo") {
            for line in meminfo.lines() {
                if let Some(rest) = line.strip_prefix("MemTotal:") {
                    if let Some(kb_str) = rest.split_whitespace().next() {
                        if let Ok(kb) = kb_str.parse::<u64>() {
                            return (kb / 1024).max(2048) as u32;
                        }
                    }
                }
            }
        }
    }
    #[cfg(target_os = "macos")]
    {
        if let Ok(out) = std::process::Command::new("sysctl")
            .args(["-n", "hw.memsize"])
            .output()
        {
            if out.status.success() {
                if let Ok(bytes) = String::from_utf8_lossy(&out.stdout).trim().parse::<u64>() {
                    return (bytes / (1024 * 1024)).max(2048) as u32;
                }
            }
        }
    }
    #[cfg(target_os = "windows")]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        if let Ok(out) = std::process::Command::new("powershell")
            .args([
                "-NoProfile",
                "-Command",
                "(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory",
            ])
            .creation_flags(CREATE_NO_WINDOW)
            .output()
        {
            if out.status.success() {
                if let Ok(bytes) = String::from_utf8_lossy(&out.stdout).trim().parse::<u64>() {
                    return (bytes / (1024 * 1024)).max(2048) as u32;
                }
            }
        }
        if let Ok(out) = std::process::Command::new("wmic")
            .args(["computersystem", "get", "TotalPhysicalMemory", "/value"])
            .creation_flags(CREATE_NO_WINDOW)
            .output()
        {
            if out.status.success() {
                let text = String::from_utf8_lossy(&out.stdout);
                for line in text.lines() {
                    if let Some(val) = line.trim().strip_prefix("TotalPhysicalMemory=") {
                        if let Ok(bytes) = val.trim().parse::<u64>() {
                            return (bytes / (1024 * 1024)).max(2048) as u32;
                        }
                    }
                }
            }
        }
    }
    16384
}

fn extract_evidence_line(text: &str, patterns: &[&str]) -> String {
    for line in text.lines() {
        if patterns.iter().any(|p| line.contains(p)) {
            let clean = line.trim();
            if clean.chars().count() > 220 {
                let truncated: String = clean.chars().take(217).collect();
                return format!("{truncated}...");
            }
            return clean.to_string();
        }
    }
    String::new()
}

fn class_version_to_java_major(class_ver: u32) -> u32 {
    match class_ver {
        0..=52 => 8,
        v => v.saturating_sub(44),
    }
}

pub(crate) fn evaluate_crash_signatures(
    log_text: &str,
    mc_version: &str,
    loader: &str,
    current_ram_mb: u32,
    system_ram_mb: u32,
) -> Vec<CrashDiagnosis> {
    let mut out = Vec::new();
    let lower = log_text.to_ascii_lowercase();

    // 1. Java class file / runtime mismatch
    if log_text.contains("UnsupportedClassVersionError")
        || log_text.contains("compiled by a more recent version of the Java Runtime")
    {
        let evidence = extract_evidence_line(
            log_text,
            &[
                "UnsupportedClassVersionError",
                "compiled by a more recent version of the Java Runtime",
            ],
        );
        let parsed_class_ver = evidence
            .split("class file version ")
            .nth(1)
            .and_then(|s| s.split('.').next())
            .and_then(|n| n.trim().parse::<u32>().ok());

        let expected_java = parsed_class_ver
            .map(class_version_to_java_major)
            .unwrap_or_else(|| crate::java::required_major(mc_version));

        let compatible_path = JavaDetector::detect()
            .into_iter()
            .filter(|r| r.major_version >= expected_java)
            .min_by_key(|r| r.major_version)
            .map(|r| r.path);

        let (action_kind, action_label, action_payload) = match compatible_path {
            Some(path) => (
                "switch_java".to_string(),
                Some(format!("Asignar Java {expected_java}")),
                Some(path),
            ),
            None => (
                "install_java".to_string(),
                Some(format!("Instalar Java {expected_java}")),
                Some(expected_java.to_string()),
            ),
        };

        out.push(CrashDiagnosis {
            id: "java_version_mismatch".to_string(),
            score: 98,
            severity: "critical".to_string(),
            title: format!("Incompatibilidad de versión Java (requiere Java {expected_java})"),
            summary: format!(
                "Minecraft {mc_version} ({loader}) o uno de sus mods fue compilado para Java {expected_java}, superior al runtime configurado actualmente."
            ),
            evidence,
            action_kind,
            action_label,
            action_payload,
        });
    }

    // 2. OutOfMemoryError (Java heap)
    if log_text.contains("java.lang.OutOfMemoryError") || lower.contains("java heap space") {
        let evidence = extract_evidence_line(log_text, &["OutOfMemoryError", "heap space"]);
        let safe_max_ceiling = ((system_ram_mb * 70) / 100).max(2048).min(12288);
        let target_ram = (current_ram_mb + 2048).min(safe_max_ceiling).max(current_ram_mb);
        let can_bump = target_ram > current_ram_mb;

        out.push(CrashDiagnosis {
            id: "oom_heap".to_string(),
            score: 95,
            severity: "critical".to_string(),
            title: "Memoria RAM JVM agotada (OutOfMemoryError)".to_string(),
            summary: if can_bump {
                format!(
                    "El juego superó el límite actual ({current_ram_mb} MB). Puedes subirlo de forma segura a {target_ram} MB (límite recomendado según los {system_ram_mb} MB del equipo)."
                )
            } else {
                format!(
                    "El heap de Java llegó a {current_ram_mb} MB y ya está cerca del máximo seguro del equipo ({safe_max_ceiling} MB). Revisa mods pesados o fugas de memoria."
                )
            },
            evidence,
            action_kind: if can_bump {
                "bump_ram_capped".to_string()
            } else {
                "open_mods".to_string()
            },
            action_label: if can_bump {
                Some(format!("Subir RAM a {target_ram} MB"))
            } else {
                Some("Revisar mods".to_string())
            },
            action_payload: if can_bump {
                Some(target_ram.to_string())
            } else {
                None
            },
        });
    }

    // 3. Missing / incompatible mod dependency
    if log_text.contains("Incompatible mods found")
        || log_text.contains("Could not find required mod")
        || log_text.contains("Missing or unsupported mandatory dependencies")
        || log_text.contains("ModResolutionException")
    {
        let evidence = extract_evidence_line(
            log_text,
            &[
                "Incompatible mods found",
                "Could not find required mod",
                "Missing or unsupported mandatory",
                "ModResolutionException",
            ],
        );
        out.push(CrashDiagnosis {
            id: "missing_mod_dependency".to_string(),
            score: 92,
            severity: "critical".to_string(),
            title: "Dependencia de mod faltante o versión incompatible".to_string(),
            summary: format!(
                "El cargador ({loader}) detectó que falta una librería requerida o que dos mods exigen versiones distintas para MC {mc_version}."
            ),
            evidence,
            action_kind: "open_mods".to_string(),
            action_label: Some("Abrir Auditor de Mods".to_string()),
            action_payload: None,
        });
    }

    // 4. Mixin / Bytecode collision
    if log_text.contains("MixinApplyError")
        || log_text.contains("MixinTransformerError")
        || log_text.contains("java.lang.NoSuchMethodError")
    {
        let evidence = extract_evidence_line(
            log_text,
            &["MixinApplyError", "MixinTransformerError", "NoSuchMethodError"],
        );
        out.push(CrashDiagnosis {
            id: "mixin_or_abi_conflict".to_string(),
            score: 85,
            severity: "warning".to_string(),
            title: "Conflicto de Mixin o ABI entre mods".to_string(),
            summary: "Un mod intenta inyectar código incompatible con otra modificación o con esta versión exacta de Minecraft.".to_string(),
            evidence,
            action_kind: "open_mods".to_string(),
            action_label: Some("Gestionar mods".to_string()),
            action_payload: None,
        });
    }

    // 5. OpenGL / Driver
    if log_text.contains("Pixel format not accelerated")
        || log_text.contains("GLFW error")
        || log_text.contains("WGL: The driver does not appear to support OpenGL")
    {
        let evidence = extract_evidence_line(
            log_text,
            &["Pixel format not accelerated", "GLFW error", "support OpenGL"],
        );
        out.push(CrashDiagnosis {
            id: "opengl_context_error".to_string(),
            score: 88,
            severity: "critical".to_string(),
            title: "Error inicializando contexto gráfico OpenGL / GLFW".to_string(),
            summary: "Actualiza los drivers de tu GPU o verifica que Wayland/X11 y los permisos gráficos del sistema no bloqueen aceleración 3D.".to_string(),
            evidence,
            action_kind: "none".to_string(),
            action_label: None,
            action_payload: None,
        });
    }

    out.sort_by(|a, b| b.score.cmp(&a.score));
    out
}

fn is_builtin_mod_id(id: &str) -> bool {
    matches!(
        id.to_ascii_lowercase().as_str(),
        "minecraft"
            | "java"
            | "fabric"
            | "fabricloader"
            | "quilt_loader"
            | "quilted_fabric_loader"
            | "forge"
            | "neoforge"
            | "fml"
    )
}

fn read_zip_text<R: Read + std::io::Seek>(archive: &mut ZipArchive<R>, name: &str) -> Option<String> {
    let mut entry = archive.by_name(name).ok()?;
    let mut out = String::new();
    entry.by_ref().take(MAX_METADATA_BYTES).read_to_string(&mut out).ok()?;
    Some(out)
}

fn inspect_mod_jar(path: &Path, filename: &str, pinned: bool) -> ParsedJarInfo {
    let enabled = !filename.ends_with(".disabled");
    let mut info = ParsedJarInfo {
        filename: filename.to_string(),
        enabled,
        pinned,
        corrupt_reason: None,
        primary_ids: Vec::new(),
        provided_ids: Vec::new(),
        required_deps: Vec::new(),
        detected_loaders: HashSet::new(),
    };

    let meta = match fs::metadata(path) {
        Ok(m) => m,
        Err(e) => {
            info.corrupt_reason = Some(format!("No se pudo leer metadatos: {e}"));
            return info;
        }
    };
    if meta.len() == 0 {
        info.corrupt_reason = Some("Archivo vacío (0 bytes)".to_string());
        return info;
    }

    let file = match File::open(path) {
        Ok(f) => f,
        Err(e) => {
            info.corrupt_reason = Some(format!("Error abriendo archivo: {e}"));
            return info;
        }
    };

    let mut archive = match ZipArchive::new(file) {
        Ok(a) => a,
        Err(_) => {
            info.corrupt_reason = Some("Cabecera ZIP/JAR inválida o descarga incompleta".to_string());
            return info;
        }
    };

    // 1. fabric.mod.json
    if let Some(txt) = read_zip_text(&mut archive, "fabric.mod.json") {
        if let Ok(json) = serde_json::from_str::<Value>(&txt) {
            info.detected_loaders.insert("fabric".to_string());
            if let Some(id) = json.get("id").and_then(|v| v.as_str()) {
                let clean = id.trim().to_ascii_lowercase();
                if !clean.is_empty() && !is_builtin_mod_id(&clean) {
                    info.primary_ids.push(clean.clone());
                }
            }
            if let Some(provides) = json.get("provides").and_then(|v| v.as_array()) {
                for p in provides {
                    if let Some(s) = p.as_str() {
                        info.provided_ids.push(s.trim().to_ascii_lowercase());
                    }
                }
            }
            if let Some(deps) = json.get("depends").and_then(|v| v.as_object()) {
                for (dep_id, range_val) in deps {
                    let clean = dep_id.trim().to_ascii_lowercase();
                    if !is_builtin_mod_id(&clean) {
                        let range = range_val.as_str().unwrap_or("*").to_string();
                        info.required_deps.push((clean, range));
                    }
                }
            }
        }
    }

    // 2. quilt.mod.json
    if let Some(txt) = read_zip_text(&mut archive, "quilt.mod.json") {
        if let Ok(json) = serde_json::from_str::<Value>(&txt) {
            info.detected_loaders.insert("quilt".to_string());
            if let Some(ql) = json.get("quilt_loader") {
                if let Some(id) = ql.get("id").and_then(|v| v.as_str()) {
                    let clean = id.trim().to_ascii_lowercase();
                    if !clean.is_empty() && !is_builtin_mod_id(&clean) {
                        info.primary_ids.push(clean);
                    }
                }
                if let Some(provides) = ql.get("provides").and_then(|v| v.as_array()) {
                    for p in provides {
                        if let Some(pid) = p.get("id").and_then(|v| v.as_str()) {
                            info.provided_ids.push(pid.trim().to_ascii_lowercase());
                        }
                    }
                }
                if let Some(deps) = ql.get("depends").and_then(|v| v.as_array()) {
                    for d in deps {
                        if let Some(obj) = d.as_object() {
                            let optional = obj.get("optional").and_then(|v| v.as_bool()).unwrap_or(false);
                            if !optional {
                                if let Some(id) = obj.get("id").and_then(|v| v.as_str()) {
                                    let clean = id.trim().to_ascii_lowercase();
                                    if !is_builtin_mod_id(&clean) {
                                        info.required_deps.push((clean, "*".to_string()));
                                    }
                                }
                            }
                        } else if let Some(s) = d.as_str() {
                            let clean = s.trim().to_ascii_lowercase();
                            if !is_builtin_mod_id(&clean) {
                                info.required_deps.push((clean, "*".to_string()));
                            }
                        }
                    }
                }
            }
        }
    }

    // 3. Forge / NeoForge mods.toml
    for (toml_name, loader_tag) in [
        ("META-INF/neoforge.mods.toml", "neoforge"),
        ("META-INF/mods.toml", "forge"),
    ] {
        if let Some(txt) = read_zip_text(&mut archive, toml_name) {
            info.detected_loaders.insert(loader_tag.to_string());
            parse_forge_toml(&txt, &mut info);
        }
    }

    // 4. Jar-in-Jar metadata (permite reconocer submódulos embebidos como fabric-api submodules)
    if let Some(jij) = read_zip_text(&mut archive, "META-INF/jarjar/metadata.json") {
        if let Ok(json) = serde_json::from_str::<Value>(&jij) {
            if let Some(jars) = json.get("jars").and_then(|v| v.as_array()) {
                for j in jars {
                    if let Some(id) = j
                        .get("identifier")
                        .and_then(|i| i.get("artifact"))
                        .and_then(|a| a.as_str())
                    {
                        info.provided_ids.push(id.trim().to_ascii_lowercase());
                    }
                }
            }
        }
    }

    info.primary_ids.sort();
    info.primary_ids.dedup();
    info.provided_ids.sort();
    info.provided_ids.dedup();
    info
}

fn parse_forge_toml(txt: &str, info: &mut ParsedJarInfo) {
    let mut section = String::new();
    let mut current_dep_id: Option<String> = None;
    let mut current_dep_mandatory: Option<bool> = None;
    let mut current_dep_type: Option<String> = None;

    let flush_dep = |id: Option<String>,
                     mand: Option<bool>,
                     dtype: Option<String>,
                     out: &mut Vec<(String, String)>| {
        if let Some(dep_id) = id {
            let clean = dep_id.trim().to_ascii_lowercase();
            let is_required = dtype
                .as_deref()
                .map(|t| t.eq_ignore_ascii_case("required"))
                .unwrap_or_else(|| mand.unwrap_or(false));
            if is_required && !is_builtin_mod_id(&clean) {
                out.push((clean, "*".to_string()));
            }
        }
    };

    for raw in txt.lines() {
        let line = raw.split('#').next().unwrap_or("").trim();
        if line.is_empty() {
            continue;
        }
        if line.starts_with('[') {
            if section.starts_with("[[dependencies") {
                flush_dep(
                    current_dep_id.take(),
                    current_dep_mandatory.take(),
                    current_dep_type.take(),
                    &mut info.required_deps,
                );
            }
            section = line.to_string();
            continue;
        }
        if let Some((k, v)) = line.split_once('=') {
            let key = k.trim();
            let val = v.trim().trim_matches('"').trim_matches('\'');
            if section.starts_with("[[mods]]") || section.starts_with("[mods]") {
                if key == "modId" {
                    let clean = val.to_ascii_lowercase();
                    if !clean.is_empty() && !is_builtin_mod_id(&clean) {
                        info.primary_ids.push(clean);
                    }
                }
            } else if section.starts_with("[[dependencies") {
                match key {
                    "modId" => current_dep_id = Some(val.to_string()),
                    "mandatory" => current_dep_mandatory = Some(val.eq_ignore_ascii_case("true")),
                    "type" => current_dep_type = Some(val.to_string()),
                    _ => {}
                }
            }
        }
    }
    if section.starts_with("[[dependencies") {
        flush_dep(
            current_dep_id,
            current_dep_mandatory,
            current_dep_type,
            &mut info.required_deps,
        );
    }
}

fn satisfy_fabric_alias(present: &mut HashSet<String>) {
    if present.contains("fabric-api") {
        present.insert("fabric".to_string());
    }
    if present.contains("fabric") {
        present.insert("fabric-api".to_string());
    }
    if present.contains("quilted_fabric_api") || present.contains("qsl") {
        present.insert("fabric".to_string());
        present.insert("fabric-api".to_string());
    }
}

fn evaluate_parsed_mods(parsed: &[ParsedJarInfo], instance_loader: &str) -> ModAuditResult {
    let mut issues = Vec::new();
    let target_loader = instance_loader.trim().to_ascii_lowercase();
    let enabled_files = parsed.iter().filter(|m| m.enabled).count();
    let pinned_count = parsed.iter().filter(|m| m.pinned).count();

    let mut active_id_owners: HashMap<String, Vec<String>> = HashMap::new();
    let mut active_provided: HashSet<String> = HashSet::new();

    for m in parsed {
        if let Some(ref reason) = m.corrupt_reason {
            issues.push(ModAuditIssue {
                severity: "error".to_string(),
                kind: "corrupt".to_string(),
                filename: m.filename.clone(),
                mod_id: None,
                detail: reason.clone(),
                suggestion: "Elimina este archivo y vuelve a descargarlo desde Descargas.".to_string(),
            });
            continue;
        }
        if m.enabled {
            for id in &m.primary_ids {
                active_id_owners
                    .entry(id.clone())
                    .or_default()
                    .push(m.filename.clone());
                active_provided.insert(id.clone());
            }
            for pid in &m.provided_ids {
                active_provided.insert(pid.clone());
            }
        }
    }
    satisfy_fabric_alias(&mut active_provided);

    for (mod_id, owners) in &active_id_owners {
        if owners.len() > 1 {
            issues.push(ModAuditIssue {
                severity: "error".to_string(),
                kind: "duplicate".to_string(),
                filename: owners.join(", "),
                mod_id: Some(mod_id.clone()),
                detail: format!(
                    "El mod ID '{mod_id}' aparece activo en {} archivos ({}).",
                    owners.len(),
                    owners.join(", ")
                ),
                suggestion: "Desactiva o elimina la copia duplicada para evitar un fallo al arrancar.".to_string(),
            });
        }
    }

    for m in parsed {
        if m.corrupt_reason.is_some() {
            continue;
        }

        if m.pinned {
            issues.push(ModAuditIssue {
                severity: "info".to_string(),
                kind: "pinned_lock".to_string(),
                filename: m.filename.clone(),
                mod_id: m.primary_ids.first().cloned(),
                detail: "Versión bloqueada (pin): excluida de 'Actualizar todos'.".to_string(),
                suggestion: "Desbloquea el pin si deseas incluirlo en actualizaciones masivas.".to_string(),
            });
        }

        if !m.enabled {
            continue;
        }

        if target_loader != "vanilla" && !m.detected_loaders.is_empty() {
            let compatible = match target_loader.as_str() {
                "fabric" => m.detected_loaders.contains("fabric"),
                "quilt" => m.detected_loaders.contains("quilt") || m.detected_loaders.contains("fabric"),
                "forge" => m.detected_loaders.contains("forge"),
                "neoforge" => m.detected_loaders.contains("neoforge") || m.detected_loaders.contains("forge"),
                _ => true,
            };
            if !compatible {
                let detected: Vec<String> = m.detected_loaders.iter().cloned().collect();
                issues.push(ModAuditIssue {
                    severity: "warning".to_string(),
                    kind: "loader_mismatch".to_string(),
                    filename: m.filename.clone(),
                    mod_id: m.primary_ids.first().cloned(),
                    detail: format!(
                        "Metadatos para [{}], pero la instancia usa '{}'.",
                        detected.join(", "),
                        instance_loader
                    ),
                    suggestion: "Verifica si necesitas la variante para este cargador (o Sinytra Connector en Forge/NeoForge).".to_string(),
                });
            }
        }

        let mut reported_missing: HashSet<String> = HashSet::new();
        for (dep_id, range) in &m.required_deps {
            if !active_provided.contains(dep_id) && reported_missing.insert(dep_id.clone()) {
                issues.push(ModAuditIssue {
                    severity: "error".to_string(),
                    kind: "missing_dependency".to_string(),
                    filename: m.filename.clone(),
                    mod_id: Some(dep_id.clone()),
                    detail: format!(
                        "'{}' declara dependencia obligatoria de '{}' ({}).",
                        m.filename, dep_id, range
                    ),
                    suggestion: format!(
                        "Instala o activa el mod/librería '{dep_id}' para evitar crash de carga."
                    ),
                });
            }
        }
    }

    let error_count = issues.iter().filter(|i| i.severity == "error").count();
    let warning_count = issues.iter().filter(|i| i.severity == "warning").count();

    ModAuditResult {
        supported: true,
        reason_if_unsupported: None,
        scanned_files: parsed.len(),
        enabled_files,
        pinned_count,
        error_count,
        warning_count,
        issues,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_crash_signatures_oom_clamped_by_system_ram() {
        let log = "java.lang.OutOfMemoryError: Java heap space\n\tat net.minecraft.Foo.bar(Foo.java:10)";
        let diags = evaluate_crash_signatures(log, "1.21.4", "fabric", 3072, 4096);
        assert_eq!(diags[0].id, "oom_heap");
        assert_eq!(diags[0].action_kind, "open_mods"); // 70% of 4096 = 2867 < current 3072 -> doesn't over-allocate
    }

    #[test]
    fn test_crash_signatures_unsupported_class_version() {
        let log = "java.lang.UnsupportedClassVersionError: net/minecraft/Main has been compiled by a more recent version of the Java Runtime (class file version 65.0)";
        let diags = evaluate_crash_signatures(log, "1.21.4", "fabric", 4096, 16384);
        assert!(!diags.is_empty());
        assert_eq!(diags[0].id, "java_version_mismatch");
        assert!(diags[0].title.contains("Java 21"));
    }

    #[test]
    fn test_audit_detects_duplicates_and_respects_provides() {
        let mods = vec![
            ParsedJarInfo {
                filename: "fabric-api-0.110.jar".to_string(),
                enabled: true,
                pinned: true,
                corrupt_reason: None,
                primary_ids: vec!["fabric-api".to_string()],
                provided_ids: vec!["fabric-api-base".to_string()],
                required_deps: vec![],
                detected_loaders: HashSet::from(["fabric".to_string()]),
            },
            ParsedJarInfo {
                filename: "my-mod-a.jar".to_string(),
                enabled: true,
                pinned: false,
                corrupt_reason: None,
                primary_ids: vec!["coolmod".to_string()],
                provided_ids: vec![],
                required_deps: vec![("fabric-api-base".to_string(), "*".to_string())],
                detected_loaders: HashSet::from(["fabric".to_string()]),
            },
            ParsedJarInfo {
                filename: "my-mod-b.jar".to_string(),
                enabled: true,
                pinned: false,
                corrupt_reason: None,
                primary_ids: vec!["coolmod".to_string()],
                provided_ids: vec![],
                required_deps: vec![("missing-lib".to_string(), ">=1.0".to_string())],
                detected_loaders: HashSet::from(["fabric".to_string()]),
            },
        ];

        let report = evaluate_parsed_mods(&mods, "fabric");
        assert_eq!(report.pinned_count, 1);
        assert!(report.issues.iter().any(|i| i.kind == "duplicate" && i.mod_id.as_deref() == Some("coolmod")));
        assert!(report.issues.iter().any(|i| i.kind == "missing_dependency" && i.mod_id.as_deref() == Some("missing-lib")));
        // fabric-api-base was provided, so no false positive for my-mod-a
        assert!(!report.issues.iter().any(|i| i.mod_id.as_deref() == Some("fabric-api-base")));
    }

    #[test]
    fn test_analyze_crash_text_live_stderr() {
        let stderr = "Error: A JNI error has occurred\njava.lang.UnsupportedClassVersionError: net/minecraft/client/main/Main has been compiled by a more recent version of the Java Runtime (class file version 69.0)";
        let res = analyze_crash_text("26.1", "fabric", 4096, stderr, "consola en vivo (stdout/stderr)");
        assert!(res.supported);
        assert_eq!(res.source_file.as_deref(), Some("consola en vivo (stdout/stderr)"));
        assert!(!res.diagnoses.is_empty());
        assert_eq!(res.diagnoses[0].id, "java_version_mismatch");
    }
}
