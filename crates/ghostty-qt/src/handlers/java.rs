use crate::bridge::events::{AsyncUiUpdate, QtEventQueue};
use crate::bridge::util::{is_en, shared_runtime, tr_bi};
use ghostty_core::java::disco::JavaBuildPackage;
use ghostty_core::java::JavaDetector;
use std::sync::Arc;

pub fn detect_java(queue: Arc<QtEventQueue>) {
    shared_runtime().spawn_blocking(move || {
        let list = JavaDetector::detect();
        let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
        queue.push_ui(AsyncUiUpdate::JavaRuntimes(json));
    });
}

pub fn fetch_java_releases(queue: Arc<QtEventQueue>) {
    shared_runtime().spawn(async move {
        if let Ok(rel) = ghostty_core::java::adoptium::available_releases().await {
            let json = serde_json::to_string(&rel)
                .unwrap_or_else(|_| "[8,11,17,21,24,25,26,27]".to_string());
            queue.push_ui(AsyncUiUpdate::JavaReleases(json));
        }
    });
}

pub fn fetch_java_catalog(queue: Arc<QtEventQueue>) {
    shared_runtime().spawn(async move {
        let catalog = ghostty_core::java::disco::fetch_catalog().await;
        let json = serde_json::to_string(&catalog).unwrap_or_else(|_| "null".to_string());
        queue.push_ui(AsyncUiUpdate::JavaCatalog(json));
    });
}

pub fn fetch_java_builds(
    queue: Arc<QtEventQueue>,
    vendor: String,
    major_version: i32,
    package_type: String,
    release_status: String,
) {
    let maj = major_version.max(8) as u32;
    shared_runtime().spawn(async move {
        match ghostty_core::java::disco::fetch_builds(&vendor, maj, &package_type, &release_status)
            .await
        {
            Ok(list) => {
                let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                queue.push_ui(AsyncUiUpdate::JavaBuilds(json));
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::JavaBuilds("[]".to_string()));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: "Error consultando versiones Java".to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn install_java_build(queue: Arc<QtEventQueue>, pkg: JavaBuildPackage, label: String) {
    shared_runtime().spawn(async move {
        match ghostty_core::java::disco::install_package(pkg).await {
            Ok(info) => {
                let list = JavaDetector::detect();
                let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                queue.push_ui(AsyncUiUpdate::JavaRuntimes(json));
                queue.push_ui(AsyncUiUpdate::DownloadingJava(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: if is_en() {
                        format!("{label} installed")
                    } else {
                        format!("{label} instalado")
                    },
                    message: info.path,
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::DownloadingJava(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error descargando Java", "Failed downloading Java").to_string(),
                    message: e,
                });
            }
        }
    });
}

pub fn download_java_runtime(queue: Arc<QtEventQueue>, vendor: String, major_version: i32) {
    let v = vendor.to_ascii_lowercase();
    let maj = major_version.max(8) as u32;
    shared_runtime().spawn(async move {
        match ghostty_core::java::disco::install_vendor_major(&v, maj, "jdk").await {
            Ok(info) => {
                let list = JavaDetector::detect();
                let json = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
                queue.push_ui(AsyncUiUpdate::JavaRuntimes(json));
                queue.push_ui(AsyncUiUpdate::DownloadingJava(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "success".to_string(),
                    title: if is_en() {
                        format!("Java {maj} installed")
                    } else {
                        format!("Java {maj} instalado")
                    },
                    message: info.path,
                });
            }
            Err(e) => {
                queue.push_ui(AsyncUiUpdate::DownloadingJava(false));
                queue.push_ui(AsyncUiUpdate::Toast {
                    kind: "error".to_string(),
                    title: tr_bi("Error descargando Java", "Failed downloading Java").to_string(),
                    message: e,
                });
            }
        }
    });
}
