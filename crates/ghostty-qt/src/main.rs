mod controller;
mod instances_model;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QQuickStyle, QString, QUrl};

fn main() {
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
