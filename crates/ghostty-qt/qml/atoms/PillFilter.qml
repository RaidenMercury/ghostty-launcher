import QtQuick
import ".."

Rectangle {
    id: root
    property var theme
    property string label: ""
    property int count: -1
    property string iconName: ""
    property bool active: false
    property bool filledAccent: false
    property int pillHeight: 26

    signal clicked()
    signal rightClicked(real gx, real gy)

    height: pillHeight
    width: innerRow.implicitWidth + 20
    radius: pillHeight / 2

    color: active
        ? (filledAccent
            ? (root.theme ? root.theme.accent : "#10b981")
            : (root.theme ? root.theme.accentSoft : "#2210b981"))
        : (pillArea.containsMouse ? "#14ffffff" : "#0affffff")

    border.width: filledAccent && active ? 0 : 1
    border.color: active
        ? (root.theme ? root.theme.accentBorder : "#6610b981")
        : (pillArea.containsMouse ? "#1fffffff" : "#12ffffff")

    Behavior on color { ColorAnimation { duration: 130 } }

    Row {
        id: innerRow
        anchors.centerIn: parent
        spacing: 5

        Icon {
            visible: root.iconName.length > 0
            width: 11; height: 11
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            color: (root.active && root.filledAccent)
                ? (root.theme ? root.theme.accentFg : "#ffffff")
                : (root.active ? (root.theme ? root.theme.accent : "#10b981") : "#d1d5db")
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: (root.active && root.filledAccent)
                ? (root.theme ? root.theme.accentFg : "#ffffff")
                : (root.active ? (root.theme ? root.theme.accent : "#10b981") : "#e2e7ef")
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: 11
            font.weight: root.active ? Font.Bold : Font.Medium
        }

        Text {
            visible: root.count >= 0
            anchors.verticalCenter: parent.verticalCenter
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
