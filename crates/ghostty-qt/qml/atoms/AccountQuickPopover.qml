import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

Item {
    id: root
    property var theme
    property var controller
    property var accountsList: []
    property bool isOpen: false

    signal closeRequested()
    signal openAccountsModal()

    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    width: 260
    height: popCol.implicitHeight + 16
    z: 220
    transformOrigin: Item.TopRight

    Behavior on opacity {
        NumberAnimation { duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
    }
    scale: isOpen ? 1.0 : 0.94
    Behavior on scale {
        NumberAnimation { duration: root.theme ? root.theme.durBase : 170; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
    }

    Rectangle {
        anchors.fill: parent
        radius: 13
        color: root.theme ? root.theme.bgSurface : "#12151b"
        border.width: 1
        border.color: root.theme ? root.theme.borderStrong : "#1fffffff"

        SoftGlow {
            anchors.fill: parent; z: -1; radius: 13; shadowOnly: true; shadowColor: "#cc000000"; shadowBlur: 0.78; shadowOffsetY: 10
        }

        MouseArea {
            anchors.fill: parent
            focus: false
            onClicked: function(mouse) { mouse.accepted = true }
        }

        ColumnLayout {
            id: popCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.bottomMargin: 2
                Text {
                    Layout.fillWidth: true
                    text: root.theme ? root.theme.tr("quick_acc_switch") : "CAMBIO RÁPIDO DE CUENTA"
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
                Text {
                    text: "" + root.accountsList.length
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                    font.features: root.theme ? root.theme.tnumFeatures : ({})
                    font.pixelSize: 10
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(200, contentHeight)
                clip: true
                spacing: 2
                model: root.accountsList
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: accRowItem
                    required property var modelData
                    width: ListView.view.width
                    height: 38
                    radius: 8
                    readonly property bool isCur: root.controller && modelData.id === root.controller.active_account_id
                    color: isCur ? (root.theme ? root.theme.accentSoft : "#2210b981") : (accRowArea.containsMouse ? "#12ffffff" : "transparent")
                    border.width: isCur ? 1 : 0
                    border.color: root.theme ? root.theme.accentBorder : "#5510b981"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8; anchors.rightMargin: 8
                        spacing: 9
                        PlayerHead {
                            Layout.preferredWidth: 24; Layout.preferredHeight: 24
                            username: modelData.username || ""
                            skinUrl: modelData.skin_url || ""
                            theme: root.theme
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                text: modelData.username || ""
                                color: "#f4f6f9"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                font.weight: accRowItem.isCur ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.account_type === "Microsoft" ? "Microsoft" : (modelData.account_type === "ElyBy" ? "Ely.by" : "Offline")
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                            }
                        }
                        Icon {
                            visible: accRowItem.isCur
                            Layout.preferredWidth: 13; Layout.preferredHeight: 13
                            name: "check"
                            color: root.theme ? root.theme.accent : "#10b981"
                        }
                    }

                    MouseArea {
                        id: accRowArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.controller && !accRowItem.isCur) root.controller.set_active_account(modelData.id)
                            root.closeRequested()
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

            GhostButton {
                theme: root.theme
                fillWidth: true
                variant: "subtle"
                buttonHeight: 30
                pixelSize: 11
                iconName: "user"
                text: root.theme ? root.theme.tr("manage_acc_skins") : "Gestionar cuentas y skins..."
                onClicked: {
                    root.closeRequested()
                    root.openAccountsModal()
                }
            }
        }
    }
}
