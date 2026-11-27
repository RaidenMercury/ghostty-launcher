import QtQuick
import ".."
import QtQuick.Layouts

// Contenedor modal unificado: scrim blur real, cierre exclusivo en scrim/Esc/X, entrada scale 0.965->1.0
Item {
    id: root
    anchors.fill: parent
    z: 120
    property var theme
    property Item blurSource: null
    property bool isOpen: false
    property real modalWidth: 680
    property real modalMaxHeight: 620
    property real modalHeight: -1 // -1 = shrink-to-fit contenido hasta modalMaxHeight
    property string title: ""
    property string subtitle: ""
    property string headerIcon: "" // opcional: icono lucide o ruta de InstanceIcon
    property bool isInstanceIcon: false
    property alias headerExtra: extraSlot.data
    default property alias body: bodySlot.data

    signal closeRequested()

    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    Behavior on opacity {
        NumberAnimation {
            duration: root.theme ? root.theme.durFast : 140
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
        }
    }

    BackdropBlur {
        anchors.fill: parent
        theme: root.theme
        sourceItem: root.blurSource
        active: root.visible
        scrimOpacity: 0.78
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: cardFrame
        anchors.centerIn: parent
        width: Math.min(root.width - 40, root.modalWidth)
        height: root.modalHeight > 0
            ? Math.min(root.height - 44, root.modalHeight)
            : Math.min(root.height - 44, Math.min(root.modalMaxHeight, mainCol.implicitHeight + 36))
        radius: 14
        color: root.theme ? root.theme.bgSurface : "#12151b"
        border.width: 1
        border.color: root.theme ? root.theme.borderStrong : "#1fffffff"

        scale: root.isOpen ? 1.0 : 0.95
        Behavior on scale {
            NumberAnimation {
                duration: root.theme ? root.theme.durDrawer : 220
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.theme ? root.theme.easeDrawer : [0.32, 0.72, 0.0, 1.0]
            }
        }

        SoftGlow {
            anchors.fill: parent
            z: -1
            radius: 14
            shadowOnly: true
            shadowColor: "#d4000000"
            shadowBlur: 0.85
            shadowOffsetY: 12
        }

        // Bloqueo absoluto de misclicks internos (debe ir antes de mainCol)
        MouseArea {
            anchors.fill: parent
            focus: false
            onClicked: function(mouse) { mouse.accepted = true }
        }

        ColumnLayout {
            id: mainCol
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // Header unificada (opcional si title vacío)
            RowLayout {
                visible: root.title.length > 0
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    visible: root.headerIcon.length > 0 && !root.isInstanceIcon
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 9
                    color: root.theme ? root.theme.accentSoft : "#2210b981"
                    border.width: 1
                    border.color: root.theme ? root.theme.accentBorder : "#4410b981"
                    Icon {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: root.headerIcon
                        color: root.theme ? root.theme.accent : "#10b981"
                    }
                }

                InstanceIcon {
                    visible: root.headerIcon.length > 0 && root.isInstanceIcon
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    iconSource: root.headerIcon
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.title
                        color: root.theme ? root.theme.textPrimary : "#f4f6f9"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        visible: root.subtitle.length > 0
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.subtitle
                        color: root.theme ? root.theme.textMuted : "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }
                }

                RowLayout {
                    id: extraSlot
                    spacing: 8
                }

                GhostButton {
                    theme: root.theme
                    compact: true
                    buttonHeight: 30
                    cornerRadius: 8
                    iconName: "close"
                    pixelSize: 11
                    onClicked: root.closeRequested()
                }
            }

            ColumnLayout {
                id: bodySlot
                Layout.fillWidth: true
                Layout.fillHeight: root.modalHeight > 0
                spacing: 12
            }
        }
    }
}
