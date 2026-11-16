import QtQuick
import QtQuick.Layouts
import "../atoms"

ColumnLayout {
    id: root
    property var theme
    property int resWidth: 1920
    property int resHeight: 1080
    property bool fullscreen: false
    property string serverConnect: ""
    property string closeBehavior: "keep" // "keep" | "minimize" | "close"

    signal updateResWidth(int v)
    signal updateResHeight(int v)
    signal toggleFullscreen()
    signal updateServerConnect(string v)
    signal updateCloseBehavior(string v)

    spacing: 18

    // RESOLUCIÓN DE PANTALLA Y VENTANA
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: "RESOLUCIÓN DE PANTALLA Y VENTANA"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { text: "Resolución de renderizado al iniciar instancias."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        RowLayout {
            Layout.fillWidth: true; Layout.topMargin: 4; spacing: 14
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 5
                Text { text: "Ancho (px)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: "" + root.resWidth; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n) && n >= 320) root.updateResWidth(n) } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 5
                Text { text: "Alto (px)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: "" + root.resHeight; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n) && n >= 240) root.updateResHeight(n) } }
            }
        }

        Row {
            Layout.topMargin: 4; spacing: 9
            Rectangle {
                width: 17; height: 17; radius: 4; anchors.verticalCenter: parent.verticalCenter
                color: root.fullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#f4f6f9"
                border.width: 1; border.color: root.fullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#44ffffff"
                Text { visible: root.fullscreen; anchors.centerIn: parent; text: "✓"; color: "#ffffff"; font.pixelSize: 11; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleFullscreen() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.theme ? root.theme.tr("fullscreen_flag") : "Iniciar Minecraft directamente en Pantalla Completa (--fullscreen)"
                color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleFullscreen() }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // CONEXIÓN DIRECTA Y COMPORTAMIENTO
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: "CONEXIÓN DIRECTA Y COMPORTAMIENTO"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { text: "Servidor automático al entrar y acción de la ventana del launcher."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        Text { Layout.topMargin: 4; text: "Servidor Auto-Conectar (Opcional)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        GlassInput {
            Layout.fillWidth: true; Layout.maximumWidth: 460
            theme: root.theme; boxHeight: 38; monospace: true
            placeholderText: "ej. play.hypixel.net:25565"
            text: root.serverConnect
            onEdited: function(v) { root.updateServerConnect(v) }
        }

        Text { Layout.topMargin: 4; text: "Al iniciar el juego:"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        Row {
            spacing: 8
            Repeater {
                model: [
                    { id: "keep",     label: "Mantener Abierto" },
                    { id: "minimize", label: "Minimizar Isla" },
                    { id: "close",    label: "Cerrar Launcher" }
                ]
                delegate: PillFilter {
                    required property var modelData
                    theme: root.theme
                    label: modelData.label
                    pillHeight: 34
                    active: root.closeBehavior === modelData.id
                    onClicked: root.updateCloseBehavior(modelData.id)
                }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 4
        Text { text: "AVISO LEGAL Y MARCA REGISTRADA"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.Bold }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: "GhosttyLauncher no está afiliado ni respaldado por Mojang Studios ni Microsoft Corporation. Minecraft es una marca registrada de Mojang Synergies AB."
            color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11
        }
    }
}
