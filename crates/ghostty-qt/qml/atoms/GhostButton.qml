import QtQuick
import ".."
import QtQuick.Layouts

Rectangle {
    id: root
    property var theme
    property string text: ""
    property string iconName: ""
    property bool iconFilled: false
    property string variant: "ghost" // "primary" | "ghost" | "danger" | "subtle"
    property bool compact: false
    property bool fillWidth: false
    property bool enabledButton: true
    property int buttonHeight: 36
    property int cornerRadius: 10
    property int pixelSize: 12
    property int horizontalPadding: 14
    property alias hovered: btnArea.containsMouse

    signal clicked()

    implicitHeight: buttonHeight
    implicitWidth: compact ? buttonHeight : (contentRow.implicitWidth + horizontalPadding * 2)
    Layout.preferredHeight: buttonHeight
    Layout.preferredWidth: fillWidth ? -1 : implicitWidth
    Layout.fillWidth: fillWidth

    radius: cornerRadius
    opacity: enabledButton ? 1.0 : 0.50

    readonly property color baseBg: {
        if (variant === "primary") return root.theme ? root.theme.accent : "#10b981"
        if (variant === "danger") return btnArea.containsMouse ? "#28ef4444" : "#14ef4444"
        if (variant === "subtle") return btnArea.containsMouse ? "#12ffffff" : "transparent"
        return btnArea.containsMouse ? (root.theme ? root.theme.controlBgHover : "#17ffffff") : (root.theme ? root.theme.controlBg : "#0affffff")
    }

    color: (variant === "primary" && btnArea.containsMouse)
        ? (root.theme ? root.theme.accentHover : "#34d399")
        : baseBg
    border.width: variant === "subtle" && !btnArea.containsMouse ? 0 : 1
    border.color: {
        if (variant === "primary") return "#29ffffff"
        if (variant === "danger") return btnArea.containsMouse ? "#66ef4444" : "#33ef4444"
        return btnArea.containsMouse ? (root.theme ? root.theme.borderStrong : "#1fffffff") : (root.theme ? root.theme.borderHairline : "#0fffffff")
    }

    scale: !enabledButton ? 1.0 : (btnArea.pressed ? 0.975 : (btnArea.containsMouse ? 1.01 : 1.0))
    Behavior on scale {
        NumberAnimation {
            duration: root.theme ? root.theme.durFast : 120
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.theme ? root.theme.easeCurve : [0.16, 1.0, 0.3, 1.0]
        }
    }
    Behavior on color { ColorAnimation { duration: 140 } }

    // Sombra sutil hacia abajo en botones primarios (glass-button-primary)
    SoftGlow {
        visible: root.variant === "primary" && root.enabledButton
        anchors.fill: parent
        z: -1
        radius: root.cornerRadius
        shadowOnly: false
        glowColor: root.theme ? root.theme.accent : "#10b981"
        glowOpacity: btnArea.containsMouse ? 0.30 : 0.20
        blurMax: 18
        blurAmount: 0.85
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 7

        Icon {
            visible: root.iconName.length > 0
            width: root.pixelSize + 2
            height: root.pixelSize + 2
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            filled: root.iconFilled
            color: {
                if (root.variant === "primary") return root.theme ? root.theme.accentFg : "#ffffff"
                if (root.variant === "danger") return "#fca5a5"
                return btnArea.containsMouse ? "#ffffff" : (root.theme ? root.theme.textSecondary : "#e2e7ef")
            }
        }

        Text {
            visible: !root.compact && root.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: {
                if (root.variant === "primary") return root.theme ? root.theme.accentFg : "#ffffff"
                if (root.variant === "danger") return "#fca5a5"
                return btnArea.containsMouse ? "#ffffff" : (root.theme ? root.theme.textSecondary : "#e2e7ef")
            }
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: root.pixelSize
            font.weight: root.variant === "primary" ? Font.Bold : Font.Medium
        }
    }

    MouseArea {
        id: btnArea
        anchors.fill: parent
        enabled: root.enabledButton
        hoverEnabled: true
        cursorShape: root.enabledButton ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
