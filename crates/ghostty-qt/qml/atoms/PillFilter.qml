import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: root
    property var theme
    property string label: ""
    property int count: -1
    property string iconName: ""
    property bool active: false
    property bool filledAccent: false
    property int pillHeight: 28
    property int horizontalPadding: 11
    property int cornerRadius: 8
    property bool pillShape: false
    property bool fillWidth: false

    signal clicked()
    signal rightClicked(real gx, real gy)

    implicitHeight: pillHeight
    implicitWidth: innerRow.implicitWidth + horizontalPadding * 2
    Layout.preferredHeight: pillHeight
    Layout.preferredWidth: fillWidth ? -1 : implicitWidth
    Layout.fillWidth: fillWidth

    radius: pillShape ? (pillHeight / 2) : cornerRadius

    color: active
        ? (filledAccent
            ? (root.theme ? root.theme.accent : "#10b981")
            : (root.theme ? root.theme.accentSoft : "#2210b981"))
        : (pillArea.containsMouse ? "#14ffffff" : "#0affffff")

    border.width: filledAccent && active ? 0 : 1
    border.color: active
        ? (root.theme ? root.theme.accentBorder : "#6610b981")
        : (pillArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.36) : "#4410b981") : "#12ffffff")

    scale: pillArea.pressed ? 0.97 : 1.0
    Behavior on scale {
        NumberAnimation {
            duration: root.theme ? root.theme.durPress : 110
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
        }
    }
    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
    Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

    PointerGlow {
        theme: root.theme
        enabledGlow: !root.active
        cornerRadius: root.radius
        glowRadius: 56
        maxOpacity: 0.22
        activeOverride: pillArea.containsMouse
        manualX: pillArea.containsMouse ? pillArea.mouseX : -1
        manualY: pillArea.containsMouse ? pillArea.mouseY : -1
    }

    Row {
        id: innerRow
        anchors.centerIn: parent
        spacing: 5

        Icon {
            visible: root.iconName.length > 0
            width: 11; height: 11; size: 11
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            color: (root.active && root.filledAccent)
                ? (root.theme ? root.theme.accentFg : "#ffffff")
                : (root.active ? (root.theme ? root.theme.accent : "#10b981") : "#d1d5db")
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.label
            color: (root.active && root.filledAccent)
                ? (root.theme ? root.theme.accentFg : "#ffffff")
                : (root.active ? (root.theme ? root.theme.accent : "#10b981") : "#e2e7ef")
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: 11
            // Peso constante: evita que el texto crezca/salte al activar y se solape con botones vecinos
            font.weight: Font.DemiBold
        }

        Text {
            visible: root.count >= 0
            anchors.verticalCenter: parent.verticalCenter
            verticalAlignment: Text.AlignVCenter
            text: "(" + root.count + ")"
            color: (root.active && root.filledAccent)
                ? (root.theme ? root.theme.accentFg : "#ffffff")
                : (root.active ? (root.theme ? root.theme.accent : "#10b981") : "#6b7280")
            font.family: root.theme ? root.theme.monoFont : "Monospace"
            font.features: root.theme ? root.theme.tnumFeatures : ({})
            font.pixelSize: 10
        }
    }

    MouseArea {
        id: pillArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                var pt = mapToItem(null, mouse.x, mouse.y)
                root.rightClicked(pt.x, pt.y)
            } else {
                root.clicked()
            }
        }
    }
}
