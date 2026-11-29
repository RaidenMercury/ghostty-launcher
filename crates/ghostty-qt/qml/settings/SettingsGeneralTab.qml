import QtQuick
import QtQuick.Layouts
import "../atoms"

ColumnLayout {
    id: root
    property var theme
    property var controller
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
        Text { text: root.theme ? root.theme.tr("gen_res_section") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { text: root.theme ? root.theme.tr("gen_res_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        RowLayout {
            Layout.fillWidth: true; Layout.topMargin: 4; spacing: 14
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 5
                Text { text: root.theme ? root.theme.tr("width_px") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: "" + root.resWidth; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n) && n >= 320) root.updateResWidth(n) } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 5
                Text { text: root.theme ? root.theme.tr("height_px") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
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
                text: root.theme ? root.theme.tr("fullscreen_flag") : ""
                color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleFullscreen() }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // CONEXIÓN DIRECTA Y COMPORTAMIENTO
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: root.theme ? root.theme.tr("gen_behavior_section") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { text: root.theme ? root.theme.tr("gen_behavior_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        Text { Layout.topMargin: 4; text: root.theme ? root.theme.tr("gen_autoconnect_opt") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        GlassInput {
            Layout.fillWidth: true; Layout.maximumWidth: 460
            theme: root.theme; boxHeight: 38; monospace: true
            placeholderText: root.theme ? root.theme.tr("gen_autoconnect_ph") : ""
            text: root.serverConnect
            onEdited: function(v) { root.updateServerConnect(v) }
        }

        Text { Layout.topMargin: 4; text: root.theme ? root.theme.tr("gen_on_launch") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        SegmentedControl {
            theme: root.theme
            controlHeight: 34
            equalWidths: false
            currentValue: root.closeBehavior
            options: [
                { id: "keep",     label: root.theme ? root.theme.tr("close_keep") : "" },
                { id: "minimize", label: root.theme ? root.theme.tr("close_minimize") : "" },
                { id: "close",    label: root.theme ? root.theme.tr("close_launcher") : "" }
            ]
            onSelected: function(v) { root.updateCloseBehavior(v) }
        }
    }

    property string cfProxyInput: {
        try { return JSON.parse(controller ? controller.config_json : "{}").curseforge_proxy_url || "" }
        catch (e) { return "" }
    }
    property string cfKeyInput: {
        try { return JSON.parse(controller ? controller.config_json : "{}").curseforge_api_key || "" }
        catch (e) { return "" }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: root.theme ? root.theme.tr("cf_section_title") : "CURSEFORGE API & PROXY"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: root.theme ? root.theme.tr("cf_section_desc") : ""
            color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11
        }
        GlassInput {
            Layout.fillWidth: true; boxHeight: 34; theme: root.theme
            placeholderText: root.theme ? root.theme.tr("cf_proxy_ph") : ""
            text: root.cfProxyInput
            onEdited: function(v) { root.cfProxyInput = v }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            GlassInput {
                Layout.fillWidth: true; boxHeight: 34; theme: root.theme
                echoMode: TextInput.Password
                placeholderText: root.theme ? root.theme.tr("cf_key_ph") : ""
                text: root.cfKeyInput
                onEdited: function(v) { root.cfKeyInput = v }
            }
            GhostButton {
                theme: root.theme; variant: "accent_subtle"; buttonHeight: 34; cornerRadius: 8; pixelSize: 11
                text: root.theme ? root.theme.tr("cf_save_btn") : "Guardar CurseForge"
                onClicked: if (root.controller) root.controller.save_curseforge_settings(root.cfProxyInput, root.cfKeyInput)
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 4
        Text { text: root.theme ? root.theme.tr("legal_title") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.Bold }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: root.theme ? root.theme.tr("legal_desc") : ""
            color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11
        }
    }
}
