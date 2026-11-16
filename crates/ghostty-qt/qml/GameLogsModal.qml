import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller
    property var instancesModel

    modalWidth: 740
    modalMaxHeight: 540
    title: (root.theme ? root.theme.tr("logs_title") : "Consola de Salida JVM") + " · " + (root.instancesModel ? root.instancesModel.selected_name : "Minecraft")
    subtitle: (root.controller && root.controller.playing_instance_id.length > 0)
        ? (root.theme ? root.theme.tr("logs_running") : "Proceso en ejecución")
        : (root.theme ? root.theme.tr("logs_finished") : "Proceso finalizado")
    headerIcon: "terminal"
    onCloseRequested: root.isOpen = false

    headerExtra: [
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "sparkles"; pixelSize: 11
            text: (root.controller && root.controller.is_analyzing_crash) ? "Analizando..." : "Diagnosticar"
            onClicked: if (root.controller && root.instancesModel) root.controller.analyze_instance_crash(root.instancesModel.selected_id)
        },
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "copy"; pixelSize: 11; text: "Copiar"
            onClicked: { logCopyHelper.selectAll(); logCopyHelper.copy() }
        },
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "trash"; pixelSize: 11; text: "Limpiar"
            onClicked: if (root.controller) root.controller.clear_logs()
        },
        GhostButton {
            visible: root.controller && root.controller.playing_instance_id.length > 0
            theme: root.theme; variant: "danger"; buttonHeight: 30; cornerRadius: 8; iconName: "square"; iconFilled: true; pixelSize: 11; text: "Detener"
            onClicked: if (root.controller) root.controller.stop_instance()
        }
    ]

    readonly property var logLines: {
        try { return JSON.parse(controller ? controller.logs_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var crashAnalysis: {
        try { return JSON.parse(controller ? controller.crash_analysis_json : "null") }
        catch (e) { return null }
    }

    onIsOpenChanged: {
        if (isOpen && controller && instancesModel && instancesModel.selected_id.length > 0) {
            controller.load_instance_logs(instancesModel.selected_id)
        }
    }

    TextEdit { id: logCopyHelper; visible: false; text: root.logLines.join("\n") }

    // Panel de diagnóstico si existe
    Rectangle {
        visible: root.crashAnalysis !== null && root.crashAnalysis.diagnoses && root.crashAnalysis.diagnoses.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: diagCol.implicitHeight + 16
        radius: 10
        color: "#1ff59e0b"
        border.width: 1; border.color: "#55f59e0b"
        ColumnLayout {
            id: diagCol; anchors.fill: parent; anchors.margins: 10; spacing: 6
            Repeater {
                model: (root.crashAnalysis && root.crashAnalysis.diagnoses) ? root.crashAnalysis.diagnoses : []
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true; spacing: 8
                    Text { Layout.fillWidth: true; text: (modelData.title || "") + " — " + (modelData.summary || ""); color: "#fde68a"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap }
                    GhostButton {
                        visible: (modelData.action_label || "").length > 0
                        theme: root.theme; variant: "primary"; buttonHeight: 26; pixelSize: 10; text: modelData.action_label || ""
                        onClicked: if (root.controller && root.instancesModel) root.controller.apply_crash_fix(root.instancesModel.selected_id, modelData.action_kind || "", modelData.action_payload || "")
                    }
                }
            }
        }
    }

    // Consola oscura compacta (shrink-to-fit igual a 08_wk_logs_modal.png!)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(340, Math.max(150, logsList.contentHeight + 24))
        radius: 10
        color: "#090b0f"
        border.width: 1
        border.color: root.theme ? root.theme.borderHairline : "#14ffffff"
        clip: true

        ListView {
            id: logsList
            anchors.fill: parent
            anchors.margins: 12
            spacing: 2
            model: root.logLines
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Text {
                required property string modelData
                width: logsList.width
                text: modelData
                color: modelData.indexOf("ERROR") >= 0 || modelData.indexOf("FATAL") >= 0 ? "#fca5a5"
                    : (modelData.indexOf("WARN") >= 0 ? "#fcd34d" : "#cbd5e1")
                font.family: root.theme ? root.theme.monoFont : "Monospace"
                font.pixelSize: 11
                wrapMode: Text.WrapAnywhere
            }
        }
    }
}
