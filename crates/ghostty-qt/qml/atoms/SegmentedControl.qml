pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: root
    property var theme
    property var options: [] // [{ id: "", label: "", icon: "" }]
    property string currentValue: ""
    property int controlHeight: 32
    property int cornerRadius: 9
    property bool fillWidth: false
    property bool equalWidths: true
    property int fontPixelSize: 11

    signal selected(string value)

    implicitHeight: controlHeight
    implicitWidth: segRow.implicitWidth + 6
    Layout.preferredHeight: controlHeight
    Layout.preferredWidth: fillWidth ? -1 : implicitWidth
    Layout.fillWidth: fillWidth

    radius: cornerRadius
    color: root.theme ? root.theme.bgCard : "#171b23"
    border.width: 1
    border.color: root.theme ? root.theme.borderHairline : "#12ffffff"

    RowLayout {
        id: segRow
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3

        Repeater {
            model: root.options
            delegate: Rectangle {
                id: segBtn
                required property var modelData
                readonly property bool act: root.currentValue === (modelData.id || "")
                readonly property bool hasIcon: (modelData.icon || "").length > 0

                Layout.fillWidth: root.equalWidths
                Layout.fillHeight: true
                Layout.preferredWidth: root.equalWidths ? 1 : (segInner.implicitWidth + 18)
                implicitWidth: segInner.implicitWidth + 18
                radius: Math.max(5, root.cornerRadius - 2)

                color: act
                    ? (root.theme ? root.theme.accent : "#10b981")
                    : (segArea.containsMouse ? "#12ffffff" : "transparent")

                scale: segArea.pressed ? 0.97 : 1.0
                Behavior on scale {
                    NumberAnimation {
                        duration: root.theme ? root.theme.durPress : 110
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
                    }
                }
                Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                PointerGlow {
                    theme: root.theme
                    enabledGlow: !segBtn.act
                    cornerRadius: segBtn.radius
                    glowRadius: 56
                    maxOpacity: 0.22
                    activeOverride: segArea.containsMouse
                    manualX: segArea.containsMouse ? segArea.mouseX : -1
                    manualY: segArea.containsMouse ? segArea.mouseY : -1
                }

                Row {
                    id: segInner
                    anchors.centerIn: parent
                    spacing: 5

                    Icon {
                        visible: segBtn.hasIcon
                        width: root.fontPixelSize + 1
                        height: root.fontPixelSize + 1
                        size: root.fontPixelSize + 1
                        anchors.verticalCenter: parent.verticalCenter
                        name: segBtn.modelData.icon || ""
                        color: segBtn.act
                            ? (root.theme ? root.theme.accentFg : "#ffffff")
                            : (segArea.containsMouse ? "#f4f6f9" : "#9ca3af")
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: segBtn.modelData.label || ""
                        color: segBtn.act
                            ? (root.theme ? root.theme.accentFg : "#ffffff")
                            : (segArea.containsMouse ? "#f4f6f9" : "#d1d5db")
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: root.fontPixelSize
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: segArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(segBtn.modelData.id || "")
                }
            }
        }
    }
}
