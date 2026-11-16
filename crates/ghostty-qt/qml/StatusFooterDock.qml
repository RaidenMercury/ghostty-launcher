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
    color: root.theme ? root.theme.bgSurface : "#12151b"

    readonly property bool isRunning: controller ? (controller.playing_instance_id.length > 0 || controller.is_launching) : false
    readonly property string accType: controller ? controller.active_account_type : "Offline"
    readonly property bool isHorizon: instancesModel && (instancesModel.selected_loader || "").toLowerCase() === "horizon"

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: root.theme ? root.theme.borderHairline : "#14ffffff"
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        spacing: 12

        Row {
            spacing: 12
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                height: 22
                width: statusRow.implicitWidth + 10
                radius: 6
                color: statusArea.containsMouse ? "#12ffffff" : "transparent"

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        width: 7; height: 7; radius: 3.5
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
                        font.weight: Font.Medium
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
                width: 1; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: "#14ffffff"
            }

            Row {
                visible: root.instancesModel && root.instancesModel.selected_id.length > 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Icon { width: 12; height: 12; name: "cpu"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: root.isHorizon ? "Horizon (Rust)" : (root.instancesModel ? root.instancesModel.selected_loader : "")
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.capitalization: Font.Capitalize
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                visible: root.instancesModel && root.instancesModel.selected_id.length > 0 && !root.isHorizon
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Icon { width: 12; height: 12; name: "hard-drive"; color: "#9ca3af"; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: root.instancesModel ? (Math.round(root.instancesModel.selected_ram_mb / 1024) + " GB RAM") : ""
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.features: root.theme ? root.theme.tnumFeatures : ({})
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        Item { Layout.fillWidth: true }

        Row {
            spacing: 10
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                visible: root.accType !== "Offline" && root.controller && root.controller.active_account_id.length > 0
                height: 22
                width: refreshRow.implicitWidth + 14
                radius: 11
                color: refreshArea.containsMouse ? "#1affffff" : "#0cffffff"

                Row {
                    id: refreshRow
                    anchors.centerIn: parent
                    spacing: 5
                    Icon { width: 11; height: 11; name: "refresh"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: root.theme ? root.theme.tr("reload_session") : "Recargar sesión"
                        color: "#e2e7ef"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10
                        font.weight: Font.Medium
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
                width: accFooterRow.implicitWidth + 12
                radius: 6
                color: accFooterArea.containsMouse ? "#12ffffff" : "transparent"

                Row {
                    id: accFooterRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon {
                        width: 13; height: 13
                        name: root.accType === "Microsoft" ? "shield" : "circle_dot"
                        color: root.accType === "Microsoft" ? "#34d399" : (root.theme ? root.theme.accent : "#10b981")
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.controller ? root.controller.active_account_name : "GhostPlayer"
                        color: "#e2e7ef"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Rectangle {
                        height: 16
                        width: typeText.implicitWidth + 10
                        radius: 4
                        color: "#0fffffff"
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            id: typeText
                            anchors.centerIn: parent
                            text: root.accType
                            color: "#9ca3af"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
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
                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                font.features: root.theme ? root.theme.tnumFeatures : ({})
                font.pixelSize: 11
            }
        }
    }
}
