mod bridge;
mod clipboard;
mod controller;
mod handlers;
mod instances_model;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QQuickStyle, QString, QUrl};

fn register_extra_qt_plugins() {
    if let Ok(exe) = std::env::current_exe() {
        let mut candidates = Vec::new();
        if let Some(dir) = exe.parent() {
            candidates.push(dir.join("../plugins"));
            candidates.push(dir.join("../qt6-extra-plugins/usr/lib/x86_64-linux-gnu/qt6/plugins"));
            candidates
                .push(dir.join("../../qt6-extra-plugins/usr/lib/x86_64-linux-gnu/qt6/plugins"));
        }
        let mut paths: Vec<std::path::PathBuf> = std::env::var_os("QT_PLUGIN_PATH")
            .map(|v| std::env::split_paths(&v).collect())
            .unwrap_or_default();
        for c in candidates {
            if let Ok(canon) = std::fs::canonicalize(&c) {
                if !paths.contains(&canon) {
                    paths.push(canon);
                }
            }
        }
        if let Ok(joined) = std::env::join_paths(&paths) {
            if !paths.is_empty() {
                std::env::set_var("QT_PLUGIN_PATH", joined);
            }
        }
    }
}

fn main() {
    register_extra_qt_plugins();
    let mut app = QGuiApplication::new();
    QGuiApplication::set_desktop_file_name(&QString::from("com.ghostty.launcher"));

    QQuickStyle::set_style(&QString::from("Basic"));
    cxx_qt::init_qml_module!("com.ghostty.launcher");

    let mut engine = QQmlApplicationEngine::new();
    if let Some(engine_pin) = engine.as_mut() {
        engine_pin.load(&QUrl::from("qrc:/qt/qml/com/ghostty/launcher/qml/Main.qml"));
    }

    if let Some(app_pin) = app.as_mut() {
        std::process::exit(app_pin.exec());
    }
}
