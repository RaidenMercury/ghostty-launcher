import QtQuick

Item {
    id: root
    property var theme
    property string mood: "idle" // "idle" | "happy" | "loading" | "sleeping" | "error"
    property string size: "sm"   // "sm" | "md" | "lg"
    property string caption: ""
    property bool interactive: true
    property bool showFrame: true

    readonly property int boxSize: size === "sm" ? 44 : (size === "md" ? 72 : 96)
    readonly property int imgSize: showFrame ? (size === "sm" ? 36 : (size === "md" ? 56 : 76)) : boxSize
    property int clickSeq: 0
    property string reactionText: ""

    implicitWidth: caption.length > 0 ? Math.max(boxSize, captionLabel.implicitWidth + 16) : boxSize
    implicitHeight: caption.length > 0 ? boxSize + 24 : boxSize

    Rectangle {
        id: card
        width: root.boxSize
        height: root.boxSize
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        radius: root.size === "sm" ? 14 : 18
        color: root.showFrame ? (root.theme ? root.theme.rgba(root.theme.bgSurface, 0.92) : "#14171e") : "transparent"
        border.width: root.showFrame ? 1 : 0
        border.color: mouseArea.containsMouse && root.interactive
            ? (root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#10b981")
            : "#1affffff"

        scale: mouseArea.pressed ? 0.92 : (mouseArea.containsMouse && root.interactive ? 1.06 : 1.0)
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Rectangle {
            visible: root.showFrame
            anchors.fill: parent
            anchors.margins: 4
            radius: parent.radius - 2
            color: root.mood === "error"
                ? "#33ef4444"
                : (root.theme ? root.theme.rgba(root.theme.accent, 0.16) : "#2210b981")
            opacity: 0.65
        }

        Image {
            id: mascotImg
            width: root.imgSize
            height: root.imgSize
            anchors.centerIn: parent
            source: root.size === "sm"
                ? "qrc:/qt/qml/com/ghostty/launcher/assets/ghostty-96.png"
                : (root.size === "md"
                    ? "qrc:/qt/qml/com/ghostty/launcher/assets/ghostty-160.png"
                    : "qrc:/qt/qml/com/ghostty/launcher/assets/ghostty-256.png")
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true

            property real floatOffset: 0
            transform: Translate { y: mascotImg.floatOffset }

            // Only animate while loading or actively hovered — ZERO idle Wayland wakeup at rest!
            SequentialAnimation on floatOffset {
                running: root.visible && (root.mood === "loading" || mouseArea.containsMouse) && (!root.theme || root.theme.motionMode !== "reduced")
                loops: Animation.Infinite
                NumberAnimation { to: -2.5; duration: 550; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.5; duration: 550; easing.type: Easing.InOutSine }
            }
        }

        Rectangle {
            visible: root.mood !== "idle"
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: -3
            anchors.rightMargin: -3
            height: 16
            width: Math.max(16, badgeText.implicitWidth + 8)
            radius: 8
            color: "#d9000000"
            border.width: 1
            border.color: "#29ffffff"

            Text {
                id: badgeText
                anchors.centerIn: parent
                text: root.mood === "sleeping" ? "Zzz" : (root.mood === "loading" ? "..." : (root.mood === "error" ? "!" : "*"))
                color: root.mood === "error" ? "#f87171" : (root.theme ? root.theme.accent : "#10b981")
                font.pixelSize: 9
                font.bold: true
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: root.interactive
            enabled: root.interactive
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                var msgs = ["Boo!", "Listo!", "60 FPS", "GG!", "Craft!", " Miaw!"]
                root.reactionText = msgs[root.clickSeq % msgs.length]
                root.clickSeq += 1
                reactionTimer.restart()
            }
        }
    }

    Rectangle {
        visible: reactionTimer.running && root.reactionText.length > 0
        anchors.horizontalCenter: card.horizontalCenter
        anchors.bottom: card.top
        anchors.bottomMargin: 4
        height: 18
        width: reactLabel.implicitWidth + 12
        radius: 9
        color: "#e60c0e12"
        border.width: 1
        border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.5) : "#10b981"
        z: 20

        Text {
            id: reactLabel
            anchors.centerIn: parent
            text: root.reactionText
            color: root.theme ? root.theme.accent : "#10b981"
            font.pixelSize: 9
            font.bold: true
        }
    }

    Timer {
        id: reactionTimer
        interval: 950
        repeat: false
    }

    Text {
        id: captionLabel
        visible: root.caption.length > 0
        anchors.top: card.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.caption
        color: root.theme ? root.theme.textMuted : "#9ca3af"
        font.pixelSize: 12
    }
}
