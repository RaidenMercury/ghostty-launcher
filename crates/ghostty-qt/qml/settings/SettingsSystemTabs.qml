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
                color: act ? (root.theme ? root.theme.accentSoft : "#2210b981") : (rtArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                border.width: 1
                border.color: act ? (root.theme ? root.theme.accent : "#10b981") : (rtArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.38) : "#44ffffff") : "#12ffffff")
                scale: rtArea.pressed ? 0.985 : 1.0
                Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                PointerGlow {
                    theme: root.theme; enabledGlow: !rtItem.act; cornerRadius: 10; glowRadius: 100; maxOpacity: 0.22
                    activeOverride: rtArea.containsMouse; manualX: rtArea.containsMouse ? rtArea.mouseX : -1; manualY: rtArea.containsMouse ? rtArea.mouseY : -1
                }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                    Icon { Layout.preferredWidth: 15; Layout.preferredHeight: 15; name: "cpu"; color: rtItem.act ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af" }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        Text { text: "Java " + (modelData.major_version || "?") + " · " + (modelData.vendor || ""); color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; text: modelData.path || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10; elide: Text.ElideMiddle }
                    }
                }
                MouseArea { id: rtArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.updateJavaPath(modelData.path) }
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
                    Text { Layout.fillWidth: true; text: "Memoria Mínima (-Xms MB)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    Text { text: (root.minRamMb / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.Bold }
                }
                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 38
                    monospace: true
                    placeholderText: "1024"
                    text: "" + root.minRamMb
                    onEdited: function(v) {
                        var digits = v.replace(/[^0-9]/g, "")
                        var n = parseInt(digits, 10)
                        if (!isNaN(n) && n >= 256) root.updateMinRam(Math.min(65536, n))
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: "Memoria Máxima (-Xmx MB)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    Text { text: (root.maxRamMb / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.Bold }
                }
                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 38
                    monospace: true
                    placeholderText: "4096"
                    text: "" + root.maxRamMb
                    onEdited: function(v) {
                        var digits = v.replace(/[^0-9]/g, "")
                        var n = parseInt(digits, 10)
                        if (!isNaN(n) && n >= 512) root.updateMaxRam(Math.min(65536, n))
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

    // DISCORD RPC + VISTA PREVIA EN VIVO (igual a SettingsView.tsx:671)
    ColumnLayout {
        visible: root.section === "discord"
        Layout.fillWidth: true; spacing: 14
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("discord_title") : "DISCORD RICH PRESENCE"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
            PillFilter { theme: root.theme; filledAccent: true; label: root.discordEnabled ? "Activado" : "Desactivado"; active: root.discordEnabled; onClicked: root.toggleDiscord() }
        }
        Text { text: root.theme ? root.theme.tr("discord_sub") : "Muestra tu actividad de GhosttyLauncher en tiempo real dentro de Discord"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        RowLayout {
            Layout.fillWidth: true; spacing: 14
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                Text { text: "Detalles (Línea 1)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: root.discordDetails; onEdited: function(v) { root.updateDiscordDetails(v) } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                Text { text: "Estado (Línea 2)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: root.discordState; onEdited: function(v) { root.updateDiscordState(v) } }
            }
        }

        // Vista previa realista estilo Discord Activity Card
        Rectangle {
            Layout.fillWidth: true
            Layout.maximumWidth: 440
            Layout.preferredHeight: 92
            radius: 12
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderSubtle : "#14ffffff"
            opacity: root.discordEnabled ? 1.0 : 0.45
            Behavior on opacity { NumberAnimation { duration: 160 } }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14

                Item {
                    Layout.preferredWidth: 62; Layout.preferredHeight: 62
                    Rectangle {
                        anchors.fill: parent; radius: 11; color: "#77000000"
                        border.width: 1; border.color: "#1affffff"
                        GhosttyMascot { anchors.centerIn: parent; theme: root.theme; size: "sm"; mood: "happy"; showFrame: false }
                    }
                    Rectangle {
                        width: 14; height: 14; radius: 7
                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: -2; anchors.bottomMargin: -2
                        color: root.theme ? root.theme.spectralMint : "#10b981"
                        border.width: 2.5; border.color: root.theme ? root.theme.bgSurface : "#12151b"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text {
                        text: root.theme ? root.theme.tr("discord_playing_game") : "JUGANDO A UN JUEGO"
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 0.6
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.discordDetails.length > 0 ? root.discordDetails : "GhosttyLauncher"
                        color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.discordState.length > 0 ? root.discordState : "Explorando estancias"
                        color: "#e2e7ef"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight
                    }
                    Text {
                        text: "00:42:18"
                        color: root.theme ? root.theme.spectralMint : "#10b981"
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.features: root.theme ? root.theme.tnumFeatures : ({})
                        font.pixelSize: 11
                    }
                }
            }
        }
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
