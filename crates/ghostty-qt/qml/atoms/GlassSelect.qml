import QtQuick
import ".."
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property var options: [] // [{ value: "", label: "", badge: "" }]
    property string currentValue: ""
    property string placeholder: ""
    property int controlHeight: 34
    property bool compact: false

    signal valueSelected(string value)

    implicitHeight: controlHeight
    implicitWidth: compact ? Math.max(115, btnRow.implicitWidth + 28) : 220
    Layout.preferredHeight: controlHeight

    readonly property var selectedOption: {
        for (var i = 0; i < options.length; i++) {
            if (options[i].value === currentValue) return options[i]
        }
        return options.length > 0 ? options[0] : ({ value: "", label: placeholder, badge: "" })
    }

    Rectangle {
        id: triggerBox
        anchors.fill: parent
        radius: 9
        color: triggerArea.containsMouse || menuPopup.visible
            ? (root.theme ? root.theme.bgElevated : "#1d222c")
            : (root.theme ? root.theme.bgCard : "#171b23")
        border.width: 1
        border.color: menuPopup.visible
            ? (root.theme ? root.theme.accentBorder : "#6610b981")
            : (triggerArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.36) : "#4410b981") : (root.theme ? root.theme.borderSubtle : "#14ffffff"))

        scale: triggerArea.pressed ? 0.985 : 1.0
        Behavior on scale {
            NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
        }
        Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
        Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

        PointerGlow {
            theme: root.theme
            cornerRadius: 9
            glowRadius: 72
            maxOpacity: 0.20
            activeOverride: triggerArea.containsMouse
            manualX: triggerArea.containsMouse ? triggerArea.mouseX : -1
            manualY: triggerArea.containsMouse ? triggerArea.mouseY : -1
        }

        RowLayout {
            id: btnRow
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 10
            spacing: 7

            Text {
                Layout.fillWidth: !root.compact
                text: root.selectedOption ? root.selectedOption.label : root.placeholder
                color: root.theme ? root.theme.textPrimary : "#f4f6f9"
                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                font.pixelSize: 12
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Rectangle {
                visible: (root.selectedOption && (root.selectedOption.badge || "").length > 0)
                Layout.preferredHeight: 18
                Layout.preferredWidth: badgeTxt.implicitWidth + 10
                radius: 5
                color: root.theme ? root.theme.accentSoft : "#2210b981"
                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    text: root.selectedOption ? (root.selectedOption.badge || "") : ""
                    color: root.theme ? root.theme.accent : "#10b981"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }
            }

            Icon {
                Layout.preferredWidth: 12
                Layout.preferredHeight: 12
                name: "chevron_down"
                color: root.theme ? root.theme.textMuted : "#9ca3af"
                rotation: menuPopup.visible ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 140 } }
            }
        }

        MouseArea {
            id: triggerArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (menuPopup.visible) menuPopup.close()
                else menuPopup.open()
            }
        }
    }

    Popup {
        id: menuPopup
        y: root.height + 5
        width: Math.max(root.width, 190)
        padding: 5
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                NumberAnimation { property: "scale"; from: 0.95; to: 1.0; duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
            }
        }
        exit: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                NumberAnimation { property: "scale"; from: 1.0; to: 0.96; duration: 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
            }
        }

        background: Rectangle {
            radius: 11
            color: root.theme ? root.theme.bgElevated : "#1d222c"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#1fffffff"
            SoftGlow {
                anchors.fill: parent; z: -1; radius: 11; shadowOnly: true; shadowColor: "#cc000000"; shadowBlur: 0.78; shadowOffsetY: 8
            }
        }

        contentItem: ListView {
            implicitHeight: Math.min(260, contentHeight)
            clip: true
            spacing: 2
            model: root.options
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                width: ListView.view.width
                height: 30
                radius: 7
                readonly property bool isSel: modelData.value === root.currentValue
                color: isSel
                    ? (root.theme ? root.theme.accentSoft : "#2210b981")
                    : (optArea.containsMouse ? "#12ffffff" : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: modelData.label
                        color: isSel ? (root.theme ? root.theme.accent : "#10b981") : "#e2e7ef"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                        font.weight: isSel ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: (modelData.badge || "").length > 0
                        text: modelData.badge || ""
                        color: isSel ? (root.theme ? root.theme.accent : "#10b981") : "#6b7280"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }

                MouseArea {
                    id: optArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        menuPopup.close()
                        root.valueSelected(modelData.value)
                    }
                }
            }
        }
    }
}
