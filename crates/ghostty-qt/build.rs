use cxx_qt_build::{CxxQtBuilder, QResource, QResources, QmlFile, QmlModule};
use qt_build_utils::QResourceFile;

fn main() {
    let qml_module = QmlModule::new("com.ghostty.launcher").qml_files([
        QmlFile::from("qml/Theme.qml").singleton(true),
        QmlFile::from("qml/Main.qml"),
    ]);

    let resources = QResources::new().resource(
        QResource::new()
            .prefix("/qt/qml/com/ghostty/launcher")
            .file(
                QResourceFile::new("../../src/assets/fonts/Minecraft.otf")
                    .alias("assets/fonts/Minecraft.otf"),
            )
            .file(
                QResourceFile::new("../../src/assets/fonts/Minecraft-Bold.otf")
                    .alias("assets/fonts/Minecraft-Bold.otf"),
            )
            .file(
                QResourceFile::new("../../public/ghostty-96.png")
                    .alias("assets/ghostty-96.png"),
            )
            .file(
                QResourceFile::new("../../public/minecraft-icon.png")
                    .alias("assets/minecraft-icon.png"),
            ),
    );

    CxxQtBuilder::new_qml_module(qml_module)
        .files(["src/instances_model.rs", "src/controller.rs"])
        .qt_module("Quick")
        .qt_module("QuickControls2")
        .qrc_resources(resources)
        .build();
}
