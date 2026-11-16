import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel

    signal openLogsModal()
    signal openAccountModal()

    height: 32
    color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.94) : "#14171e"
    border.width: 1
    border.color: "#14ffffff"

    readonly property bool isRunning: controller ? (controller.playing_instance_id.length > 0 || controller.is_launching) : false
    readonly property string accType: controller ? controller.active_account_type : "Offline"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        spacing: 12

        // Left: Status + Active instance + Loader/RAM
        Row {
            spacing: 10
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                height: 22
                width: statusRow.implicitWidth + 12
                radius: 6
                color: statusArea.containsMouse ? "#14ffffff" : "transparent"

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 3.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.isRunning ? "#10b981" : (root.theme ? root.theme.accent : "#10b981")
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.isRunning
                            ? (root.theme ? root.theme.tr("session_running") : "Sesión en ejecución")
                            : (root.instancesModel && root.instancesModel.selected_id.length > 0
                                ? (root.instancesModel.selected_name + " · " + root.instancesModel.selected_version)
                                : (root.theme ? root.theme.tr("status_ready") : "Listo"))
                        color: statusArea.containsMouse ? "#ffffff" : "#d1d5db"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.bold: root.isRunning
                    }
                }

                MouseArea {
                    id: statusArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openLogsModal()
                }
            }

            Rectangle {
                visible: root.instancesModel && root.instancesModel.selected_id.length > 0
                width: 1
                height: 14
                anchors.verticalCenter: parent.verticalCenter
                color: "#1fffffff"
            }

            Row {
                visible: root.instancesModel && root.instancesModel.selected_id.length > 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Icon {
                    width: 12; height: 12; name: "cpu"; color: "#9ca3af"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: root.instancesModel ? root.instancesModel.selected_loader.toUpperCase() : ""
                    color: "#9ca3af"
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "·"
                    color: "#6b7280"
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
                Icon {
                    width: 12; height: 12; name: "hard-drive"; color: "#9ca3af"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: root.instancesModel ? ((root.instancesModel.selected_ram_mb / 1024).toFixed(0) + " GB RAM") : ""
                    color: "#9ca3af"
                    font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Right: Refresh session + Active Account + Version
        Row {
            spacing: 10
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                visible: root.accType !== "Offline" && root.controller && root.controller.active_account_id.length > 0
                height: 22
                width: refreshRow.implicitWidth + 14
                radius: 6
                color: refreshArea.containsMouse ? "#1affffff" : "#0bffffff"
                border.width: 1
                border.color: "#1fffffff"

                Row {
                    id: refreshRow
                    anchors.centerIn: parent
                    spacing: 5
                    Icon {
                        width: 11; height: 11; name: "refresh"
                        color: root.theme ? root.theme.accent : "#10b981"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.theme ? root.theme.tr("reload_session") : "Recargar sesión"
                        color: "#e5e7eb"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: refreshArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.controller) root.controller.refresh_account_session(root.controller.active_account_id)
                }
            }

            Rectangle {
                height: 22
                width: accFooterRow.implicitWidth + 14
                radius: 6
                color: accFooterArea.containsMouse ? "#14ffffff" : "transparent"

                Row {
                    id: accFooterRow
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        width: 12; height: 12
                        name: root.accType !== "Offline" ? "shield" : "user"
                        color: root.accType !== "Offline" ? "#10b981" : "#f59e0b"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.controller ? root.controller.active_account_name : "GhostPlayer"
                        color: "#e5e7eb"
                        font.pixelSize: 11
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        height: 15
                        width: typeText.implicitWidth + 8
                        radius: 4
                        color: "#12ffffff"
                        border.width: 1
                        border.color: "#1fffffff"
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            id: typeText
                            anchors.centerIn: parent
                            text: root.accType
                            color: "#9ca3af"
                            font.pixelSize: 9
                        }
                    }
                }

                MouseArea {
                    id: accFooterArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openAccountModal()
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Ghostty v0.1.2"
                color: "#6b7280"
                font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                font.pixelSize: 10
            }
        }
    }
}
