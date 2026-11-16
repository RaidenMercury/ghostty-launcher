import QtQuick
import QtQuick.Layouts
import ".."
import "../atoms"

ColumnLayout {
    id: root
    property var theme
    property var controller
    property string section: "java"
    property var javaRuntimes: []
    property string selectedJavaPath: ""
    property string selectedJavaVendor: "temurin"
    property int minRamMb: 1024
    property int maxRamMb: 4096
    property string jvmArgs: ""
    property bool discordEnabled: true
    property string discordDetails: ""
    property string discordState: ""
    property int concurrentDownloads: 10

    signal updateJavaPath(string p)
    signal updateVendor(string v)
    signal updateMinRam(int mb)
    signal updateMaxRam(int mb)
    signal updateJvmArgs(string a)
    signal toggleDiscord()
    signal updateDiscordDetails(string d)
    signal updateDiscordState(string s)
    signal updateConcurrent(int n)

    spacing: 16

    // JAVA RUNTIME
    ColumnLayout {
        visible: root.section === "java"
        Layout.fillWidth: true; spacing: 12
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true; spacing: 2
                Text { text: "ENTORNOS JAVA RUNTIME DETECTADOS"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                Text { text: "Selecciona un ejecutable local o descarga un JDK gestionado."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
            }
            GhostButton {
                theme: root.theme; buttonHeight: 34; iconName: "refresh"
                text: (root.controller && root.controller.is_scanning_java) ? "Buscando..." : "Autodetectar"
                onClicked: if (root.controller) root.controller.detect_java()
            }
        }
        GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: "/usr/bin/java"; text: root.selectedJavaPath; onEdited: function(v) { root.updateJavaPath(v) } }
        Repeater {
            model: root.javaRuntimes
            delegate: Rectangle {
                id: rtItem
                required property var modelData
                Layout.fillWidth: true; Layout.preferredHeight: 46; radius: 10
                readonly property bool act: root.selectedJavaPath === modelData.path
                color: act ? (root.theme ? root.theme.accentSoft : "#2210b981") : (root.theme ? root.theme.bgCard : "#171b23")
                border.width: 1; border.color: act ? (root.theme ? root.theme.accent : "#10b981") : "#12ffffff"
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                    Icon { Layout.preferredWidth: 15; Layout.preferredHeight: 15; name: "cpu"; color: rtItem.act ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af" }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        Text { text: "Java " + (modelData.major_version || "?") + " · " + (modelData.vendor || ""); color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; text: modelData.path || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10; elide: Text.ElideMiddle }
                    }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.updateJavaPath(modelData.path) }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }
        Text { text: "DESCARGAR JAVA AUTOMÁTICO"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold }
        Row {
            spacing: 8
            Repeater {
                model: ["temurin", "zulu"]
                delegate: PillFilter { required property string modelData; theme: root.theme; label: modelData.toUpperCase(); active: root.selectedJavaVendor === modelData; onClicked: root.updateVendor(modelData) }
            }
        }
        Row {
            spacing: 8
            Repeater {
                model: [8, 17, 21]
                delegate: GhostButton {
                    required property int modelData
                    theme: root.theme; variant: "primary"; buttonHeight: 34; iconName: "download"
                    text: (root.controller && root.controller.is_downloading_java) ? "Descargando..." : ("Instalar Java " + modelData)
                    onClicked: if (root.controller) root.controller.download_java_runtime(root.selectedJavaVendor, modelData)
                }
            }
        }
    }

    // MEMORIA RAM Y JVM
    ColumnLayout {
        visible: root.section === "memory"
        Layout.fillWidth: true; spacing: 14
        Text { text: "ASIGNACIÓN DE MEMORIA RAM Y FLAGS JVM"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        RowLayout {
            Layout.fillWidth: true; spacing: 14
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: "Memoria Mínima (-Xms)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    Text { text: (root.minRamMb / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 12; font.weight: Font.Bold }
                }
                Row {
                    spacing: 6
                    Repeater {
                        model: [1024, 2048, 4096]
                        delegate: PillFilter { required property int modelData; theme: root.theme; label: (modelData/1024) + " GB"; active: root.minRamMb === modelData; onClicked: root.updateMinRam(modelData) }
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: "Memoria Máxima (-Xmx)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    Text { text: (root.maxRamMb / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 12; font.weight: Font.Bold }
                }
                Row {
                    spacing: 6
                    Repeater {
                        model: [2048, 4096, 6144, 8192, 12288]
                        delegate: PillFilter { required property int modelData; theme: root.theme; label: (modelData/1024) + "G"; active: root.maxRamMb === modelData; onClicked: root.updateMaxRam(modelData) }
                    }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }
        Text { text: "PERFILES RECOLECTOR DE BASURA (GC)"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold }
        Row {
            spacing: 8
            PillFilter { theme: root.theme; label: "G1GC (Aikar)"; active: root.jvmArgs.indexOf("UseG1GC") >= 0; onClicked: root.updateJvmArgs("-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200") }
            PillFilter { theme: root.theme; label: "ZGC Generacional (Java 21+)"; active: root.jvmArgs.indexOf("UseZGC") >= 0; onClicked: root.updateJvmArgs("-XX:+UseZGC -XX:+ZGenerational -XX:+AlwaysPreTouch") }
            PillFilter { theme: root.theme; label: "Shenandoah"; active: root.jvmArgs.indexOf("UseShenandoahGC") >= 0; onClicked: root.updateJvmArgs("-XX:+UseShenandoahGC") }
        }
        GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; text: root.jvmArgs; onEdited: function(v) { root.updateJvmArgs(v) } }
    }

    // DISCORD RPC
    ColumnLayout {
        visible: root.section === "discord"
        Layout.fillWidth: true; spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "DISCORD RICH PRESENCE"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
            PillFilter { theme: root.theme; filledAccent: true; label: root.discordEnabled ? "Activado" : "Desactivado"; active: root.discordEnabled; onClicked: root.toggleDiscord() }
        }
        Text { text: "Detalles (Línea 1)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        GlassInput { Layout.fillWidth: true; theme: root.theme; text: root.discordDetails; onEdited: function(v) { root.updateDiscordDetails(v) } }
        Text { text: "Estado (Línea 2)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        GlassInput { Layout.fillWidth: true; theme: root.theme; text: root.discordState; onEdited: function(v) { root.updateDiscordState(v) } }
    }

    // AVANZADO
    ColumnLayout {
        visible: root.section === "advanced"
        Layout.fillWidth: true; spacing: 12
        Text { text: "DESCARGAS CONCURRENTES"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Row {
            spacing: 8
            Repeater {
                model: [4, 8, 12, 16, 24]
                delegate: PillFilter { required property int modelData; theme: root.theme; label: modelData + " hilos"; active: root.concurrentDownloads === modelData; onClicked: root.updateConcurrent(modelData) }
            }
        }
    }
}
