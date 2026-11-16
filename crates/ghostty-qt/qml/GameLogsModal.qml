import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property var controller
    property var instancesModel
    property bool isOpen: false

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    z: 125
    Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

    readonly property var logLines: {
        try {
            return JSON.parse(controller ? controller.logs_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var crashAnalysis: {
        try {
            return JSON.parse(controller ? controller.crash_analysis_json : "null")
        } catch (e) {
            return null
        }
    }

    onVisibleChanged: {
        if (visible && controller && instancesModel && logLines.length === 0) {
            controller.load_instance_logs(instancesModel.selected_id)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#b806080c"
        MouseArea { anchors.fill: parent; onClicked: root.isOpen = false }
    }

    Item {
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 780)
        height: Math.min(parent.height - 36, 560)
        scale: root.isOpen ? 1.0 : 0.965
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

        SoftGlow {
            anchors.fill: parent
            shadowOnly: true
            radius: 18
            shadowBlur: 0.9
            shadowColor: "#e6000000"
            shadowOffsetY: 14
        }

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#29ffffff"
            clip: true

            // Prevent empty-space misclicks inside Logs dialog from dismissing it
            MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Icon { Layout.preferredWidth: 16; Layout.preferredHeight: 16; width: 16; height: 16; name: "terminal"; color: root.theme ? root.theme.accent : "#10b981" }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: (root.theme ? root.theme.tr("logs_title") : "CONSOLA DE LOGS") + " · " + (root.instancesModel ? root.instancesModel.selected_name : "Minecraft")
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (root.controller && root.controller.playing_instance_id.length > 0)
                            ? (root.theme ? root.theme.tr("logs_running") : "Proceso activo en ejecución")
                            : (root.theme ? root.theme.tr("logs_finished") : "Proceso finalizado / latest.log")
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 120
                    height: 30; width: 120; radius: 8
                    color: "#14ffffff"; border.width: 1; border.color: root.theme ? root.theme.accent : "#10b981"
                    Text {
                        anchors.centerIn: parent
                        text: (root.controller && root.controller.is_analyzing_crash)
                            ? (root.theme ? root.theme.tr("logs_diagnosing") : "Analizando...")
                            : (root.theme ? root.theme.tr("logs_diagnose") : "Diagnosticar")
                        color: "#f3f4f6"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.controller && root.instancesModel) root.controller.analyze_instance_crash(root.instancesModel.selected_id)
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 78
                    height: 30; width: 78; radius: 8
                    color: "#0bffffff"; border.width: 1; border.color: "#1fffffff"
                    Text { anchors.centerIn: parent; text: root.theme ? root.theme.tr("logs_clear") : "Limpiar"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.controller) root.controller.clear_logs()
                    }
                }

                Rectangle {
                    visible: root.controller && root.controller.playing_instance_id.length > 0
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 82
                    height: 30; width: 82; radius: 8
                    color: "#26ef4444"; border.width: 1; border.color: "#59ef4444"
                    Text { anchors.centerIn: parent; text: root.theme ? root.theme.tr("stop_short") : "Detener"; color: "#fca5a5"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.controller) root.controller.stop_instance()
                    }
                }

                MouseArea {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    width: 28; height: 28; cursorShape: Qt.PointingHandCursor
                    onClicked: root.isOpen = false
                    Icon { anchors.centerIn: parent; width: 14; height: 14; name: "x"; color: "#9ca3af" }
                }
            }

            // Crash Diagnostics Banner
            Rectangle {
                visible: root.crashAnalysis !== null && root.crashAnalysis.diagnoses && root.crashAnalysis.diagnoses.length > 0
                Layout.fillWidth: true
                height: diagCol.implicitHeight + 16
                radius: 10
                color: "#1af59e0b"
                border.width: 1
                border.color: "#59f59e0b"

                ColumnLayout {
                    id: diagCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    Repeater {
                        model: root.crashAnalysis && root.crashAnalysis.diagnoses ? root.crashAnalysis.diagnoses : []
                        delegate: RowLayout {
                            Layout.fillWidth: true
                            Column {
                                Layout.fillWidth: true
                                Text { text: modelData.title; color: "#fef3c7"; font.pixelSize: 12; font.bold: true }
                                Text { text: modelData.summary; color: "#fde68a"; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width }
                            }
                            Rectangle {
                                visible: (modelData.action_label || "").length > 0
                                height: 28; width: fixTxt.implicitWidth + 18; radius: 6
                                color: root.theme ? root.theme.accent : "#10b981"
                                Text { id: fixTxt; anchors.centerIn: parent; text: modelData.action_label || "Aplicar"; color: "#ffffff"; font.pixelSize: 10; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.controller && root.instancesModel) {
                                            root.controller.apply_crash_fix(
                                                root.instancesModel.selected_id,
                                                modelData.action_kind || "",
                                                modelData.action_payload || ""
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Terminal Box
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 12
                color: "#080a0e"
                border.width: 1
                border.color: "#1affffff"

                ListView {
                    id: logsView
                    anchors.fill: parent
                    anchors.margins: 12
                    clip: true
                    spacing: 3
                    model: root.logLines
                    onCountChanged: positionViewAtEnd()

                    delegate: Text {
                        width: logsView.width
                        text: modelData
                        font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                        font.pixelSize: 11
                        wrapMode: Text.WrapAnywhere
                        color: {
                            var s = modelData || ""
                            if (s.indexOf("ERROR") >= 0 || s.indexOf("Exception") >= 0) return "#f87171"
                            if (s.indexOf("WARN") >= 0) return "#fbbf24"
                            return "#d1d5db"
                        }
                    }
                }
            }
        }
        }
    }
}
