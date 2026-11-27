import QtQuick
import ".."
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property var theme
    property string text: ""
    property string iconName: ""
    property bool iconFilled: false
    property string variant: "ghost" // "primary" | "accent_subtle" | "ghost" | "danger" | "subtle"
    property bool compact: false
    property bool fillWidth: false
    property bool enabledButton: true
    property int buttonHeight: 36
    property int cornerRadius: 10
    property int pixelSize: 12
    property int horizontalPadding: 14
    property string tooltipText: ""
    property bool spinning: iconName === "loader"
    property bool alignLeft: false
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
        if (variant === "accent_subtle") return btnArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.16) : "#2910b981") : (root.theme ? root.theme.controlBg : "#0cffffff")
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
        if (variant === "accent_subtle") return btnArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.72) : "#8810b981") : (root.theme ? root.theme.rgba(root.theme.accent, 0.30) : "#4410b981")
        if (variant === "danger") return btnArea.containsMouse ? "#66ef4444" : "#33ef4444"
        if (btnArea.containsMouse) return root.theme ? root.theme.rgba(root.theme.accent, 0.36) : "#4410b981"
        return root.theme ? root.theme.borderHairline : "#0fffffff"
    }

    // Emil Kowalski: tactile press scale(0.97) ONLY — never zoom up on hover
    scale: !enabledButton ? 1.0 : (btnArea.pressed ? 0.97 : 1.0)
    Behavior on scale {
        NumberAnimation {
            duration: root.theme ? root.theme.durPress : 110
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
        }
    }
    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
    Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

    // Brillo bajo el cursor con recorte redondeado exacto según cornerRadius (0% CPU en reposo)
    PointerGlow {
        theme: root.theme
        enabledGlow: root.enabledButton && root.variant !== "primary"
        cornerRadius: root.cornerRadius
        glowRadius: Math.max(54, root.width * 0.65)
        maxOpacity: root.variant === "danger" ? 0.18 : 0.22
        customColor: root.variant === "danger" ? "#ef4444" : (root.theme ? root.theme.accent : "#10b981")
        activeOverride: btnArea.containsMouse
        manualX: btnArea.containsMouse ? btnArea.mouseX : -1
        manualY: btnArea.containsMouse ? btnArea.mouseY : -1
    }

    // Areola difuminada sutil en botones primarios (glass-button-primary)
    SoftGlow {
        visible: root.variant === "primary" && root.enabledButton
        anchors.fill: parent
        z: -1
        radius: root.cornerRadius
        shadowOnly: false
        glowColor: root.theme ? root.theme.accent : "#10b981"
        glowOpacity: btnArea.containsMouse ? 0.14 : 0.08
        blurMax: 13
        blurAmount: 0.65
    }

    Row {
        id: contentRow
        x: root.alignLeft ? root.horizontalPadding : (parent.width - width) * 0.5
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Icon {
            visible: root.iconName.length > 0
            width: root.pixelSize + 2
            height: root.pixelSize + 2
            size: root.pixelSize + 2
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            filled: root.iconFilled
            spinning: root.spinning
            color: {
                if (root.variant === "primary") return root.theme ? root.theme.accentFg : "#ffffff"
                if (root.variant === "accent_subtle") return root.theme ? root.theme.accentHover : "#6ee7b7"
                if (root.variant === "danger") return "#fca5a5"
                return btnArea.containsMouse ? "#ffffff" : (root.theme ? root.theme.textSecondary : "#e2e7ef")
            }
        }

        Text {
            visible: !root.compact && root.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.text
            color: {
                if (root.variant === "primary") return root.theme ? root.theme.accentFg : "#ffffff"
                if (root.variant === "accent_subtle") return btnArea.containsMouse ? (root.theme ? root.theme.accentHover : "#6ee7b7") : "#e2e7ef"
                if (root.variant === "danger") return "#fca5a5"
                return btnArea.containsMouse ? "#ffffff" : (root.theme ? root.theme.textSecondary : "#e2e7ef")
            }
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: root.pixelSize
            font.weight: root.variant === "primary" ? Font.Bold : Font.DemiBold
        }
    }

    MouseArea {
        id: btnArea
        anchors.fill: parent
        enabled: root.enabledButton
        hoverEnabled: true
        cursorShape: root.enabledButton ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            btnArea.forceActiveFocus()
            root.clicked()
        }
    }

    ToolTip {
        visible: btnArea.containsMouse && root.tooltipText.length > 0
        delay: 260
        text: root.tooltipText
        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
        font.pixelSize: 11
        contentItem: Text {
            text: root.tooltipText
            color: "#f4f6f9"
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: 11
            font.weight: Font.Medium
        }
        background: Rectangle {
            radius: 8
            color: root.theme ? root.theme.bgElevated : "#1d222c"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#1fffffff"
        }
    }
}
