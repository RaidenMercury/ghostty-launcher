import QtQuick
import ".."
import QtQuick.Layouts

// Acordeón exacto de WebKit (src/components/AccordionSection.tsx): limpio, sin doble caja pesada
Item {
    id: root
    property var theme
    property string title: ""
    property string subtitle: ""
    property string badge: ""
    property string iconName: ""
    property bool expanded: false
    default property alias content: bodyContainer.data

    implicitHeight: col.implicitHeight
    Layout.fillWidth: true

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 0

        // Divider superior sutil 1px (igual a WebKit border-t border-white/[0.06])
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.theme ? root.theme.borderHairline : "#0fffffff"
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 54

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 10

                Icon {
                    visible: root.iconName.length > 0
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    name: root.iconName
                    color: root.theme ? root.theme.accent : "#10b981"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    RowLayout {
                        spacing: 8
                        Text {
                            text: root.title
                            color: root.theme ? root.theme.textPrimary : "#f4f6f9"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            visible: root.badge.length > 0
                            Layout.preferredHeight: 20
                            Layout.preferredWidth: badgeLbl.implicitWidth + 14
                            radius: 10
                            color: root.theme ? root.theme.controlBg : "#0affffff"
                            border.width: 1
                            border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
                            Text {
                                id: badgeLbl
                                anchors.centerIn: parent
                                text: root.badge
                                color: root.theme ? root.theme.textMuted : "#9ca3af"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.features: root.theme ? root.theme.tnumFeatures : ({})
                                font.pixelSize: 10
                                font.weight: Font.Medium
                            }
                        }
                    }
                    Text {
                        visible: root.subtitle.length > 0
                        text: root.subtitle
                        color: root.theme ? root.theme.textSubtle : "#6b7280"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Icon {
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    name: "chevron_down"
                    color: headerArea.containsMouse ? "#f4f6f9" : "#6b7280"
                    rotation: root.expanded ? 180 : 0
                    Behavior on rotation {
                        NumberAnimation {
                            duration: root.theme ? root.theme.durBase : 180
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: root.theme ? root.theme.easeCurve : [0.16, 1.0, 0.3, 1.0]
                        }
                    }
                }
            }

            MouseArea {
                id: headerArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.expanded ? bodyContainer.implicitHeight + 12 : 0
            clip: true

            Behavior on Layout.preferredHeight {
                NumberAnimation {
                    duration: root.theme ? root.theme.durBase : 180
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.theme ? root.theme.easeCurve : [0.16, 1.0, 0.3, 1.0]
                }
            }

            ColumnLayout {
                id: bodyContainer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 10
            }
        }
    }
}
