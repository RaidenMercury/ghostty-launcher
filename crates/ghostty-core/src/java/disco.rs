//! Catálogo multi-proveedor y árbol completo de versiones Java vía Foojay Disco API v3
//! con respaldo automático de Adoptium API v3 y Azul Metadata API.
//!
//! Soporta múltiples marcas/distribuciones (Temurin, Zulu, Corretto, Liberica, Microsoft,
//! GraalVM Community, Oracle OpenJDK, SapMachine, IBM Semeru), selección de JRE/JDK,
//! canal GA/EA, listado completo de versiones/builds y descarga atómica verificada.

use std::fs;
use std::io::Write;
use std::path::Path;

use serde::{Deserialize, Serialize};
use sha1::Sha1;
use sha2::{Digest, Sha256};

use crate::java::adoptium::{extract, make_executable, stem};
use crate::java::{find_java_binary, JavaDetector};
use crate::launcher::LauncherManager;
use crate::models::SystemJavaInfo;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JavaVendorOption {
    pub id: String,
    pub name: String,
    pub vendor: String,
    pub description: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JavaMajorNode {
    pub major: u32,
    pub term_of_support: String, // "LTS" | "STS" | "MTS"
    pub release_status: String,  // "ga" | "ea"
    pub maintained: bool,
    pub versions: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JavaCatalogResponse {
    pub vendors: Vec<JavaVendorOption>,
    pub major_tree: Vec<JavaMajorNode>,
    pub source: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct JavaBuildPackage {
    pub id: String,
    pub distribution: String,
    pub distribution_label: String,
    pub major_version: u32,
    pub java_version: String,
    pub distribution_version: String,
    pub package_type: String,
    pub release_status: String,
    pub term_of_support: String,
    pub archive_type: String,
    pub filename: String,
    pub pkg_info_uri: String,
    pub direct_download_uri: Option<String>,
    pub checksum: Option<String>,
    pub checksum_type: Option<String>,
    pub lib_c_type: String,
}

pub fn curated_vendors() -> Vec<JavaVendorOption> {
    vec![
        JavaVendorOption {
            id: "temurin".to_string(),
            name: "Eclipse Temurin".to_string(),
            vendor: "Eclipse Adoptium".to_string(),
            description: "Estándar de la industria, verificado con AQAvit y SHA-256".to_string(),
        },
        JavaVendorOption {
            id: "zulu".to_string(),
            name: "Azul Zulu".to_string(),
            vendor: "Azul Systems".to_string(),
            description: "Alto rendimiento, excelente soporte ARM64/x64 y versiones heredadas".to_string(),
        },
        JavaVendorOption {
            id: "corretto".to_string(),
            name: "Amazon Corretto".to_string(),
            vendor: "Amazon AWS".to_string(),
            description: "Distribución OpenJDK de producción con soporte LTS extendido".to_string(),
        },
        JavaVendorOption {
            id: "liberica".to_string(),
            name: "BellSoft Liberica".to_string(),
            vendor: "BellSoft".to_string(),
            description: "Runtime ligero muy usado en servidores y clientes optimizados".to_string(),
        },
        JavaVendorOption {
            id: "microsoft".to_string(),
            name: "Microsoft OpenJDK".to_string(),
            vendor: "Microsoft".to_string(),
            description: "Build oficial optimizado para escritorio y juegos de Microsoft".to_string(),
        },
        JavaVendorOption {
            id: "graalvm_community".to_string(),
            name: "GraalVM Community".to_string(),
            vendor: "Oracle Labs / Community".to_string(),
            description: "Compilador JIT avanzado ideal para modpacks pesados".to_string(),
        },
        JavaVendorOption {
            id: "oracle_open_jdk".to_string(),
            name: "Oracle OpenJDK".to_string(),
            vendor: "Oracle".to_string(),
            description: "Builds oficiales de referencia de OpenJDK incluyendo versiones actuales y EA".to_string(),
        },
        JavaVendorOption {
            id: "sap_machine".to_string(),
            name: "SapMachine".to_string(),
            vendor: "SAP".to_string(),
            description: "Distribución OpenJDK mantenida con soporte LTS y últimas releases".to_string(),
        },
        JavaVendorOption {
            id: "semeru".to_string(),
            name: "IBM Semeru (OpenJ9)".to_string(),
            vendor: "IBM".to_string(),
            description: "Basado en Eclipse OpenJ9 con menor consumo de memoria RAM".to_string(),
        },
    ]
}

fn vendor_label(id: &str) -> String {
    curated_vendors()
        .into_iter()
        .find(|v| v.id.eq_ignore_ascii_case(id))
        .map(|v| v.name)
        .unwrap_or_else(|| id.to_string())
}

pub(crate) fn platform_params() -> (&'static str, &'static str, &'static str, Option<&'static str>) {
    let os = if cfg!(windows) {
        "windows"
    } else if cfg!(target_os = "macos") {
        "macos"
    } else {
        "linux"
    };
    let arch = if cfg!(target_arch = "aarch64") {
        "aarch64"
    } else {
        "x64"
    };
    let archive_type = if cfg!(windows) { "zip" } else { "tar.gz" };
    let libc = if cfg!(target_os = "linux") {
        Some("glibc")
    } else {
        None
    };
    (os, arch, archive_type, libc)
}

fn build_client(_timeout_secs: u64) -> Result<reqwest::Client, String> {
    crate::shared_http_client()
}

/// Obtiene catálogo de proveedores y árbol completo de versiones mayores actuales (GA + EA).
pub async fn fetch_catalog() -> JavaCatalogResponse {
    if let Ok(tree) = fetch_disco_major_tree().await {
        if !tree.is_empty() {
            return JavaCatalogResponse {
                vendors: curated_vendors(),
                major_tree: tree,
                source: "foojay-disco".to_string(),
            };
        }
    }

    let majors = crate::java::adoptium::available_releases()
        .await
        .unwrap_or_else(|_| vec![8, 11, 17, 21, 22, 23, 24, 25, 26, 27]);

    let mut fallback_tree: Vec<JavaMajorNode> = majors
        .into_iter()
        .rev()
        .map(|m| {
            let is_lts = matches!(m, 8 | 11 | 17 | 21 | 25 | 29);
            JavaMajorNode {
                major: m,
                term_of_support: if is_lts { "LTS" } else { "STS" }.to_string(),
                release_status: if m >= 28 { "ea" } else { "ga" }.to_string(),
                maintained: m >= 8,
                versions: Vec::new(),
            }
        })
        .collect();

    if fallback_tree.is_empty() {
        fallback_tree.push(JavaMajorNode {
            major: 21,
            term_of_support: "LTS".to_string(),
            release_status: "ga".to_string(),
            maintained: true,
            versions: Vec::new(),
        });
    }

    JavaCatalogResponse {
        vendors: curated_vendors(),
        major_tree: fallback_tree,
        source: "adoptium-fallback".to_string(),
    }
}

async fn fetch_disco_major_tree() -> Result<Vec<JavaMajorNode>, String> {
    let client = build_client(15)?;
    let resp: serde_json::Value = client
        .get("https://api.foojay.io/disco/v3.0/major_versions?ea=true&ga=true")
        .send()
        .await
        .map_err(|e| format!("Error consultando Disco API: {e}"))?
        .error_for_status()
        .map_err(|e| format!("Disco API respondió error: {e}"))?
        .json()
        .await
        .map_err(|e| format!("JSON Disco ilegible: {e}"))?;

    parse_major_tree_json(&resp)
}

pub(crate) fn parse_major_tree_json(val: &serde_json::Value) -> Result<Vec<JavaMajorNode>, String> {
    let arr = val
        .get("result")
        .and_then(|v| v.as_array())
        .ok_or("Respuesta Disco sin campo 'result'")?;

    let mut nodes = Vec::new();
    for item in arr {
        let major = item
            .get("major_version")
            .and_then(|v| v.as_u64())
            .unwrap_or(0) as u32;
        if major < 8 || major > 32 {
            continue;
        }
        let maintained = item
            .get("maintained")
            .and_then(|v| v.as_bool())
            .unwrap_or(false);
        let release_status = item
            .get("release_status")
            .and_then(|v| v.as_str())
            .unwrap_or("ga")
            .to_lowercase();
        let term_of_support = item
            .get("term_of_support")
            .and_then(|v| v.as_str())
            .unwrap_or("STS")
            .to_uppercase();
        let mut versions: Vec<String> = item
            .get("versions")
            .and_then(|v| v.as_array())
            .map(|vs| {
                vs.iter()
                    .filter_map(|x| x.as_str().map(ToString::to_string))
                    .take(40)
                    .collect()
            })
            .unwrap_or_default();

        // Filtra versiones futuras vacías sin builds reales
        if !maintained && versions.is_empty() && release_status == "ea" {
            continue;
        }
        versions.dedup();

        nodes.push(JavaMajorNode {
            major,
            term_of_support,
            release_status,
            maintained,
            versions,
        });
    }

    nodes.sort_by(|a, b| b.major.cmp(&a.major));
    Ok(nodes)
}

/// Lista los paquetes/builds descargables filtrados por proveedor, versión mayor, JRE/JDK y canal.
pub async fn fetch_builds(
    distribution: &str,
    major: u32,
    package_type: &str,
    release_status: &str,
) -> Result<Vec<JavaBuildPackage>, String> {
    let dist_clean = distribution.trim().to_ascii_lowercase();
    let dist_param = if dist_clean.is_empty() || dist_clean == "all" {
        curated_vendors()
            .into_iter()
            .map(|v| v.id)
            .collect::<Vec<_>>()
            .join(",")
    } else {
        dist_clean.clone()
    };

    let pkg_type_clean = match package_type.trim().to_ascii_lowercase().as_str() {
        "jre" => "jre",
        "jdk" => "jdk",
        _ => "",
    };

    let status_clean = match release_status.trim().to_ascii_lowercase().as_str() {
        "ga" => "ga",
        "ea" => "ea",
        _ => "",
    };

    let (os, arch, archive_type, libc) = platform_params();

    let mut url = format!(
        "https://api.foojay.io/disco/v3.0/packages?distribution={dist_param}\
         &version={major}&operating_system={os}&architecture={arch}\
         &archive_type={archive_type}&directly_downloadable=true"
    );
    if !pkg_type_clean.is_empty() {
        url.push_str(&format!("&package_type={pkg_type_clean}"));
    }
    if !status_clean.is_empty() {
        url.push_str(&format!("&release_status={status_clean}"));
    }
    if let Some(lc) = libc {
        url.push_str(&format!("&lib_c_type={lc}"));
    }

    let client = build_client(20)?;
    match client.get(&url).send().await {
        Ok(resp) if resp.status().is_success() => {
            if let Ok(json) = resp.json::<serde_json::Value>().await {
                let mut list = parse_packages_json(&json);
                // Evita saturar la lista con cientos de builds antiguos si se consultan todos los proveedores
                list.truncate(120);
                if !list.is_empty() {
                    return Ok(list);
                }
            }
        }
        _ => {}
    }

    // Fallback directo a Adoptium si Disco no devolvió resultados o falló
    if dist_clean == "temurin" || dist_clean == "all" || dist_clean.is_empty() {
        let adopt_type = if pkg_type_clean.is_empty() {
            "jdk"
        } else {
            pkg_type_clean
        };
        if let Ok(adopt_list) = fetch_adoptium_fallback(major, adopt_type).await {
            if !adopt_list.is_empty() {
                return Ok(adopt_list);
            }
        }
    }

    Ok(Vec::new())
}

pub(crate) fn parse_packages_json(val: &serde_json::Value) -> Vec<JavaBuildPackage> {
    let Some(arr) = val.get("result").and_then(|v| v.as_array()) else {
        return Vec::new();
    };

    let mut seen = std::collections::HashSet::new();
    let mut out = Vec::new();

    for item in arr {
        let id = item
            .get("id")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let filename = item
            .get("filename")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        if id.is_empty() || filename.is_empty() {
            continue;
        }
        let distribution = item
            .get("distribution")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let java_version = item
            .get("java_version")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let package_type = item
            .get("package_type")
            .and_then(|v| v.as_str())
            .unwrap_or("jdk")
            .to_string();
        let release_status = item
            .get("release_status")
            .and_then(|v| v.as_str())
            .unwrap_or("ga")
            .to_string();
        let term_of_support = item
            .get("term_of_support")
            .and_then(|v| v.as_str())
            .unwrap_or("sts")
            .to_uppercase();
        let major_version = item
            .get("major_version")
            .and_then(|v| v.as_u64())
            .unwrap_or(0) as u32;
        let distribution_version = item
            .get("distribution_version")
            .and_then(|v| v.as_str())
            .unwrap_or(&java_version)
            .to_string();
        let archive_type = item
            .get("archive_type")
            .and_then(|v| v.as_str())
            .unwrap_or("tar.gz")
            .to_string();
        let lib_c_type = item
            .get("lib_c_type")
            .and_then(|v| v.as_str())
            .unwrap_or("glibc")
            .to_string();

        // Evita variantes musl/crac en el selector salvo que no haya otra opción
        let lower_name = filename.to_ascii_lowercase();
        if lower_name.contains("-crac-") || lower_name.contains("musl") {
            continue;
        }

        let pkg_info_uri = item
            .get("links")
            .and_then(|l| l.get("pkg_info_uri"))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        if pkg_info_uri.is_empty() {
            continue;
        }

        let dedupe_key = format!("{distribution}:{package_type}:{java_version}:{filename}");
        if !seen.insert(dedupe_key) {
            continue;
        }

        out.push(JavaBuildPackage {
            id,
            distribution_label: vendor_label(&distribution),
            distribution,
            major_version,
            java_version,
            distribution_version,
            package_type,
            release_status,
            term_of_support,
            archive_type,
            filename,
            pkg_info_uri,
            direct_download_uri: None,
            checksum: None,
            checksum_type: None,
            lib_c_type,
        });
    }

    out
}

async fn fetch_adoptium_fallback(
    major: u32,
    image_type: &str,
) -> Result<Vec<JavaBuildPackage>, String> {
    let (os, arch, _, _) = platform_params();
    let adopt_os = if os == "macos" { "mac" } else { os };
    let url = format!(
        "https://api.adoptium.net/v3/assets/feature_releases/{major}/ga\
         ?architecture={arch}&image_type={image_type}&os={adopt_os}&vendor=eclipse&page_size=15"
    );
    let client = build_client(15)?;
    let releases: serde_json::Value = client
        .get(&url)
        .send()
        .await
        .map_err(|e| e.to_string())?
        .json()
        .await
        .map_err(|e| e.to_string())?;

    let Some(arr) = releases.as_array() else {
        return Ok(Vec::new());
    };

    let mut out = Vec::new();
    for rel in arr {
        let ver_str = rel
            .get("version_data")
            .and_then(|v| v.get("semver"))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let Some(binaries) = rel.get("binaries").and_then(|v| v.as_array()) else {
            continue;
        };
        for bin in binaries {
            let Some(pkg) = bin.get("package") else {
                continue;
            };
            let link = pkg
                .get("link")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            let filename = pkg
                .get("name")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            let checksum = pkg
                .get("checksum")
                .and_then(|v| v.as_str())
                .map(|s| s.to_lowercase());
            if link.is_empty() || filename.is_empty() {
                continue;
            }
            out.push(JavaBuildPackage {
                id: format!("adoptium-{major}-{filename}"),
                distribution: "temurin".to_string(),
                distribution_label: "Eclipse Temurin".to_string(),
                major_version: major,
                java_version: ver_str.clone(),
                distribution_version: ver_str.clone(),
                package_type: image_type.to_string(),
                release_status: "ga".to_string(),
                term_of_support: if matches!(major, 8 | 11 | 17 | 21 | 25) {
                    "LTS".to_string()
                } else {
                    "STS".to_string()
                },
                archive_type: if filename.ends_with(".zip") {
                    "zip".to_string()
                } else {
                    "tar.gz".to_string()
                },
                filename,
                pkg_info_uri: String::new(),
                direct_download_uri: Some(link),
                checksum,
                checksum_type: Some("sha256".to_string()),
                lib_c_type: "glibc".to_string(),
            });
        }
    }
    Ok(out)
}

/// Instala un paquete específico (por JSON de `JavaBuildPackage` o por `id` de Foojay Disco).
pub async fn install_package(pkg: JavaBuildPackage) -> Result<SystemJavaInfo, String> {
    let client = build_client(600)?;

    let (download_url, filename, checksum, checksum_type) = if let Some(uri) = pkg.direct_download_uri.clone() {
        (uri, pkg.filename.clone(), pkg.checksum.clone(), pkg.checksum_type.clone())
    } else {
        let info_url = if !pkg.pkg_info_uri.is_empty() {
            crate::security::validate_download_url(&pkg.pkg_info_uri, &[])?;
            pkg.pkg_info_uri.clone()
        } else {
            format!("https://api.foojay.io/disco/v3.0/ids/{}", pkg.id)
        };
        let info_resp: serde_json::Value = client
            .get(&info_url)
            .send()
            .await
            .map_err(|e| format!("Error obteniendo detalles del paquete Java: {e}"))?
            .error_for_status()
            .map_err(|e| format!("Disco /ids respondió error: {e}"))?
            .json()
            .await
            .map_err(|e| format!("Respuesta de paquete Java ilegible: {e}"))?;

        let entry = info_resp
            .get("result")
            .and_then(|v| v.get(0))
            .ok_or("El proveedor no devolvió información de descarga para este build")?;

        let direct_uri = entry
            .get("direct_download_uri")
            .and_then(|v| v.as_str())
            .filter(|s| !s.is_empty())
            .ok_or("Build sin URL directa de descarga")?
            .to_string();
        let fname = entry
            .get("filename")
            .and_then(|v| v.as_str())
            .filter(|s| !s.is_empty())
            .unwrap_or(&pkg.filename)
            .to_string();
        let mut csum = entry
            .get("checksum")
            .and_then(|v| v.as_str())
            .map(|s| s.trim().to_lowercase())
            .filter(|s| !s.is_empty());
        let mut ctype = entry
            .get("checksum_type")
            .and_then(|v| v.as_str())
            .map(|s| s.trim().to_lowercase())
            .filter(|s| !s.is_empty());

        if csum.is_none() {
            if let Some(csum_uri) = entry
                .get("checksum_uri")
                .and_then(|v| v.as_str())
                .filter(|s| crate::security::validate_download_url(s, &[]).is_ok())
            {
                if let Ok(resp) = client.get(csum_uri).send().await {
                    if let Ok(txt) = resp.text().await {
                        if let Some(hex) = parse_checksum_text(&txt) {
                            ctype = Some(if hex.len() == 40 { "sha1" } else { "sha256" }.to_string());
                            csum = Some(hex);
                        }
                    }
                }
            }
        }

        (direct_uri, fname, csum, ctype)
    };

    crate::security::validate_download_url(&download_url, &[])?;
    let filename = crate::security::validate_single_segment(&filename)?.to_string();

    let mut dl_policy = crate::security::DownloadPolicy::public_https(1024 * 1024 * 1024);
    dl_policy.timeout_secs = 600;
    let dl_client = crate::security::build_policy_http_client(&dl_policy)?;

    let root = LauncherManager::get_root_dir()?.join("runtimes");
    fs::create_dir_all(&root).map_err(|e| e.to_string())?;

    let part_file = root.join(format!(".download-{filename}.part"));
    let _ = fs::remove_file(&part_file);

    let download_res = download_and_verify(
        &dl_client,
        &download_url,
        &part_file,
        checksum.as_deref(),
        checksum_type.as_deref(),
    )
    .await;
    if let Err(err) = download_res {
        let _ = fs::remove_file(&part_file);
        return Err(err);
    }

    let folder_stem = stem(&filename);
    let temp_extract = root.join(format!(".extract-{folder_stem}"));
    if temp_extract.exists() {
        let _ = fs::remove_dir_all(&temp_extract);
    }
    fs::create_dir_all(&temp_extract).map_err(|e| e.to_string())?;

    if let Err(err) = extract(&part_file, &temp_extract, &filename) {
        let _ = fs::remove_file(&part_file);
        let _ = fs::remove_dir_all(&temp_extract);
        return Err(err);
    }
    let _ = fs::remove_file(&part_file);

    let probe_bin = match find_java_binary(&temp_extract, 6) {
        Some(b) => b,
        None => {
            let _ = fs::remove_dir_all(&temp_extract);
            return Err("El archivo descargado no contiene un ejecutable bin/java válido".to_string());
        }
    };
    if let Err(err) = make_executable(&probe_bin) {
        let _ = fs::remove_dir_all(&temp_extract);
        return Err(err);
    }
    if JavaDetector::probe(&probe_bin).is_none() {
        let _ = fs::remove_dir_all(&temp_extract);
        return Err(format!(
            "Java se extrajo en {} pero falló la verificación '-version'",
            probe_bin.display()
        ));
    }

    let dest = root.join(&folder_stem);
    if dest.exists() {
        fs::remove_dir_all(&dest).map_err(|e| e.to_string())?;
    }
    fs::rename(&temp_extract, &dest).map_err(|e| e.to_string())?;

    let final_bin = find_java_binary(&dest, 6)
        .ok_or("Error localizando bin/java tras instalación atómica")?;
    let info = JavaDetector::probe(&final_bin)
        .ok_or_else(|| format!("No se pudo sondear el runtime instalado en {}", final_bin.display()))?;
    if pkg.major_version > 0 && info.major_version != pkg.major_version {
        let _ = fs::remove_dir_all(&dest);
        return Err(format!(
            "El runtime instalado reportó Java {} en lugar de Java {}",
            info.major_version, pkg.major_version
        ));
    }
    Ok(info)
}

/// Instala la última build recomendada de cualquier proveedor soportado y versión mayor.
pub async fn install_vendor_major(
    vendor: &str,
    major: u32,
    package_type: &str,
) -> Result<SystemJavaInfo, String> {
    let v = vendor.trim().to_ascii_lowercase();
    if let Ok(builds) = fetch_builds(&v, major, package_type, "ga").await {
        if let Some(first) = builds.into_iter().next() {
            return install_package(first).await;
        }
    }
    if let Ok(builds) = fetch_builds(&v, major, package_type, "").await {
        if let Some(first) = builds.into_iter().next() {
            return install_package(first).await;
        }
    }
    if v.contains("zulu") || v.contains("azul") {
        crate::java::zulu::install(major).await
    } else {
        crate::java::adoptium::install(major).await
    }
}

async fn download_and_verify(
    client: &reqwest::Client,
    url: &str,
    dest: &Path,
    expected_checksum: Option<&str>,
    checksum_type: Option<&str>,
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

    let mut file = fs::File::create(dest).map_err(|e| e.to_string())?;
    let mut hasher256 = Sha256::new();
    let mut hasher1 = Sha1::new();
    while let Some(chunk) = response
        .chunk()
        .await
        .map_err(|e| format!("Descarga interrumpida: {e}"))?
    {
        hasher256.update(&chunk);
        hasher1.update(&chunk);
        file.write_all(&chunk).map_err(|e| e.to_string())?;
    }
    file.flush().map_err(|e| e.to_string())?;
    file.sync_all().map_err(|e| e.to_string())?;

    if let Some(expected) = expected_checksum.map(|s| s.trim().to_lowercase()).filter(|s| !s.is_empty()) {
        let alg = checksum_type.unwrap_or("sha256").to_ascii_lowercase();
        let actual = if alg == "sha1" || expected.len() == 40 {
            format!("{:x}", hasher1.finalize())
        } else {
            format!("{:x}", hasher256.finalize())
        };
        if actual != expected {
            return Err(format!(
                "Checksum {alg} inválido (esperado {expected}, obtenido {actual}). Descarga descartada."
            ));
        }
    }
    Ok(())
}

pub(crate) fn parse_checksum_text(text: &str) -> Option<String> {
    text.split_whitespace()
        .find(|tok| {
            (tok.len() == 64 || tok.len() == 40) && tok.bytes().all(|b| b.is_ascii_hexdigit())
        })
        .map(|s| s.to_lowercase())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_disco_major_tree_and_filters_empty_future_ea() {
        let raw = serde_json::json!({
            "result": [
                { "major_version": 30, "term_of_support": "STS", "maintained": false, "release_status": "ea", "versions": [] },
                { "major_version": 25, "term_of_support": "LTS", "maintained": true, "release_status": "ga", "versions": ["25.0.5+8", "25.0.1"] },
                { "major_version": 21, "term_of_support": "LTS", "maintained": true, "release_status": "ga", "versions": ["21.0.9+10"] }
            ]
        });
        let tree = parse_major_tree_json(&raw).unwrap();
        assert_eq!(tree.len(), 2);
        assert_eq!(tree[0].major, 25);
        assert_eq!(tree[0].term_of_support, "LTS");
        assert_eq!(tree[1].major, 21);
    }

    #[test]
    fn parses_disco_packages_and_skips_crac_or_musl() {
        let raw = serde_json::json!({
            "result": [
                {
                    "id": "abc1",
                    "distribution": "zulu",
                    "major_version": 21,
                    "java_version": "21.0.9+10",
                    "package_type": "jre",
                    "release_status": "ga",
                    "term_of_support": "lts",
                    "archive_type": "tar.gz",
                    "lib_c_type": "glibc",
                    "filename": "zulu21-ca-crac-jre21.0.9-linux_x64.tar.gz",
                    "links": { "pkg_info_uri": "https://api.foojay.io/disco/v3.0/ids/abc1" }
                },
                {
                    "id": "abc2",
                    "distribution": "temurin",
                    "major_version": 21,
                    "java_version": "21.0.9+10",
                    "package_type": "jdk",
                    "release_status": "ga",
                    "term_of_support": "lts",
                    "archive_type": "tar.gz",
                    "lib_c_type": "glibc",
                    "filename": "OpenJDK21U-jdk_x64_linux_hotspot_21.0.9_10.tar.gz",
                    "links": { "pkg_info_uri": "https://api.foojay.io/disco/v3.0/ids/abc2" }
                }
            ]
        });
        let list = parse_packages_json(&raw);
        assert_eq!(list.len(), 1);
        assert_eq!(list[0].id, "abc2");
        assert_eq!(list[0].distribution_label, "Eclipse Temurin");
    }

    #[test]
    fn extracts_sha256_from_checksum_text() {
        let txt = "9980dfa804c16b9a8cac843b5f4201910d1a46d94633f559ce283b07617a3b99  jdk.tar.gz\n";
        assert_eq!(
            parse_checksum_text(txt).as_deref(),
            Some("9980dfa804c16b9a8cac843b5f4201910d1a46d94633f559ce283b07617a3b99")
        );
    }
}
