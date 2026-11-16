import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller
    property var instancesModel

    property bool diagRequested: false
    property bool onlyErrors: false

    modalWidth: 760
    modalMaxHeight: 560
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
            tooltipText: "Analiza crash-reports y logs para resaltar errores y sugerir soluciones"
            onClicked: {
                root.diagRequested = true
                if (root.controller && root.instancesModel) {
                    root.controller.analyze_instance_crash(root.instancesModel.selected_id)
                }
            }
        },
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "chevron_down"; pixelSize: 11
            text: "Al final"
            tooltipText: "Ir directamente al final del registro"
            onClicked: logsList.positionViewAtEnd()
        },
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "copy"; pixelSize: 11; text: "Copiar"
            onClicked: { logCopyHelper.selectAll(); logCopyHelper.copy() }
        },
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "trash"; pixelSize: 11; text: "Limpiar"
            onClicked: {
                root.diagRequested = false
                root.onlyErrors = false
                if (root.controller) root.controller.clear_logs()
            }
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

    function isErrorLine(line) {
        if (!line) return false
        return line.indexOf("ERROR") >= 0
            || line.indexOf("FATAL") >= 0
            || line.indexOf("Exception") >= 0
            || line.indexOf("Caused by:") >= 0
    }

    readonly property int liveErrorCount: {
        var c = 0
        for (var i = 0; i < logLines.length; i++) if (isErrorLine(logLines[i])) c++
        return c
    }

    readonly property var displayedLines: {
        if (!root.onlyErrors) return root.logLines
        var out = []
        for (var i = 0; i < root.logLines.length; i++) {
            if (isErrorLine(root.logLines[i])) out.push(root.logLines[i])
        }
        return out
    }

    onIsOpenChanged: {
        if (isOpen && controller && instancesModel && instancesModel.selected_id.length > 0) {
            diagRequested = false
            onlyErrors = false
            controller.load_instance_logs(instancesModel.selected_id)
            scrollEndTimer.restart()
        }
    }

    Timer {
        id: scrollEndTimer
        interval: 80
        onTriggered: if (logsList.count > 0) logsList.positionViewAtEnd()
    }

    TextEdit { id: logCopyHelper; visible: false; text: root.logLines.join("\n") }

    // Panel de diagnóstico interactivo (siempre responde cuando se pulsa Diagnosticar)
    Rectangle {
        id: diagPanel
        readonly property bool hasDiagnoses: root.crashAnalysis !== null && root.crashAnalysis.diagnoses && root.crashAnalysis.diagnoses.length > 0
        readonly property bool hasIssues: hasDiagnoses || root.liveErrorCount > 0 || (root.crashAnalysis !== null && root.crashAnalysis.supported === false)
        visible: hasDiagnoses || (root.diagRequested && root.crashAnalysis !== null) || root.liveErrorCount > 0
        Layout.fillWidth: true
        Layout.preferredHeight: diagCol.implicitHeight + 16
        radius: 10
        color: hasIssues ? "#1ff59e0b" : "#1810b981"
        border.width: 1
        border.color: hasIssues ? "#55f59e0b" : "#4410b981"

        ColumnLayout {
            id: diagCol; anchors.fill: parent; anchors.margins: 10; spacing: 6

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Icon {
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    name: diagPanel.hasIssues ? "alert" : "check"
                    color: diagPanel.hasIssues ? "#fbbf24" : "#34d399"
                }
                Text {
                    Layout.fillWidth: true
                    color: diagPanel.hasIssues ? "#fde68a" : "#a7f3d0"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                    text: {
                        if (root.crashAnalysis && root.crashAnalysis.supported === false) {
                            return root.crashAnalysis.reason_if_unsupported || "Análisis JVM no disponible para este perfil."
                        }
                        if (diagPanel.hasDiagnoses) {
                            return "Diagnóstico completado · " + root.crashAnalysis.diagnoses.length + " problema(s) detectado(s):"
                        }
                        if (root.liveErrorCount > 0) {
                            return "Se detectaron " + root.liveErrorCount + " línea(s) de error/excepción resaltadas en la consola."
                        }
                        var src = (root.crashAnalysis && root.crashAnalysis.source_file) ? root.crashAnalysis.source_file : "consola actual"
                        return "Sin fallos críticos detectados (" + src + ")."
                    }
                }
                PillFilter {
                    visible: root.liveErrorCount > 0
                    theme: root.theme
                    pillHeight: 24
                    label: "Solo errores (" + root.liveErrorCount + ")"
                    active: root.onlyErrors
                    onClicked: root.onlyErrors = !root.onlyErrors
                }
            }

            Repeater {
                model: (root.crashAnalysis && root.crashAnalysis.diagnoses) ? root.crashAnalysis.diagnoses : []
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true; spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: (modelData.title || "") + " — " + (modelData.summary || "")
                        color: "#fde68a"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap
                    }
                    GhostButton {
                        visible: (modelData.action_label || "").length > 0
                        theme: root.theme; variant: "primary"; buttonHeight: 26; pixelSize: 10; text: modelData.action_label || ""
                        onClicked: if (root.controller && root.instancesModel) root.controller.apply_crash_fix(root.instancesModel.selected_id, modelData.action_kind || "", modelData.action_payload || "")
                    }
                }
            }
        }
    }

    // Consola oscura compacta con resaltado rojo sutil para errores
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
            model: root.displayedLines
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Rectangle {
                required property string modelData
                readonly property bool isErr: root.isErrorLine(modelData)
                readonly property bool isWarn: !isErr && modelData.indexOf("WARN") >= 0
                width: logsList.width
                height: logLineTxt.implicitHeight + 4
                radius: 4
                color: isErr ? "#1cef4444" : "transparent"

                Text {
                    id: logLineTxt
                    anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: parent.isErr ? 5 : 0; anchors.rightMargin: parent.isErr ? 5 : 0
                    text: parent.modelData
                    color: parent.isErr ? "#fca5a5" : (parent.isWarn ? "#fcd34d" : "#cbd5e1")
                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                    font.pixelSize: 11
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }
}
