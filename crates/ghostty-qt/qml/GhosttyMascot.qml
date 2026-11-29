import QtQuick

Item {
    id: root
    property var theme
    property string mood: "idle" // "idle" | "happy" | "celebrating" | "launching" | "loading" | "sleeping" | "sad" | "error"
    property string size: "sm"   // "sm" | "md" | "lg"
    property string caption: ""
    property bool interactive: true
    property bool showFrame: true
    property string bubblePosition: "top" // "top" | "bottom" | "right"

    signal mascotTapped()

    readonly property int boxSize: size === "sm" ? 44 : (size === "md" ? 72 : 108)
    readonly property int imgSize: showFrame ? (size === "sm" ? 36 : (size === "md" ? 56 : 84)) : boxSize
    property int clickSeq: 0
    property string reactionText: ""
    property bool hoverPulseActive: false

    readonly property bool isBusyMood: mood === "loading" || mood === "launching"
    readonly property bool isHappyMood: mood === "happy" || mood === "celebrating"
    readonly property bool isSadMood: mood === "sad" || mood === "error"
    readonly property color auraColor: isSadMood
        ? "#ef4444"
        : (isHappyMood ? "#10b981" : (root.theme ? root.theme.accent : "#10b981"))

    // Auto-stop hover float after 2.4s so resting cursor never causes idle CPU wakeups
    Timer {
        id: hoverStopTimer
        interval: 2400
        repeat: false
        onTriggered: root.hoverPulseActive = false
    }

    onMoodChanged: {
        if (isHappyMood && (!root.theme || root.theme.motionMode !== "reduced")) {
            celebrateAnim.restart()
        }
    }

    implicitWidth: caption.length > 0 ? Math.max(boxSize, captionLabel.implicitWidth + 16) : boxSize
    implicitHeight: caption.length > 0 ? boxSize + 26 : boxSize

    Item {
        id: card
        width: root.boxSize
        height: root.boxSize
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top

        // Resplandor neón radial real (Canvas estático pintado una sola vez, cero bordes circulares duros)
        Canvas {
            id: haloRing
            anchors.centerIn: parent
            width: root.boxSize + 34
            height: root.boxSize + 34
            property color glowCol: root.auraColor
            property real glowAlpha: root.isBusyMood ? 0.42 : 0.30
            onGlowColChanged: requestPaint()
            onGlowAlphaChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var cx = width * 0.5
                var cy = height * 0.5
                var r = width * 0.5
                var g = ctx.createRadialGradient(cx, cy, 2, cx, cy, r)
                var c = Qt.color(glowCol)
                g.addColorStop(0.0, Qt.rgba(c.r, c.g, c.b, glowAlpha))
                g.addColorStop(0.45, Qt.rgba(c.r, c.g, c.b, glowAlpha * 0.35))
                g.addColorStop(1.0, "transparent")
                ctx.fillStyle = g
                ctx.fillRect(0, 0, width, height)
            }

            SequentialAnimation on scale {
                running: root.visible && root.isBusyMood && (!root.theme || root.theme.motionMode !== "reduced")
                loops: Animation.Infinite
                NumberAnimation { from: 0.94; to: 1.12; duration: 750; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1.12; to: 0.94; duration: 750; easing.type: Easing.InOutSine }
            }
        }

        // Optional framed card when empty/loading screens use showFrame: true
        Rectangle {
            visible: root.showFrame
            anchors.fill: parent
            radius: root.size === "sm" ? 14 : 20
            color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.90) : "#14171e"
            border.width: 1
            border.color: (mouseArea.containsMouse && root.interactive) || root.isBusyMood
                ? (root.theme ? root.theme.rgba(root.auraColor, 0.45) : "#10b981")
                : "#1affffff"

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: parent.radius - 3
                color: root.theme ? root.theme.rgba(root.auraColor, 0.14) : "#2210b981"
                opacity: 0.7
            }
        }

        scale: mouseArea.pressed ? 0.92 : (mouseArea.containsMouse && root.interactive ? 1.07 : 1.0)
        rotation: mouseArea.containsMouse && root.interactive ? -3 : 0
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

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
            opacity: root.isSadMood ? 0.78 : 1.0

            property real floatOffset: 0
            property real hopRot: 0
            transform: [
                Translate { y: mascotImg.floatOffset + (root.isSadMood ? 2 : 0) },
                Rotation { origin.x: mascotImg.width * 0.5; origin.y: mascotImg.height * 0.5; angle: mascotImg.hopRot }
            ]

            // Active only during loading / launching or brief hover interaction -> 0% idle CPU!
            SequentialAnimation on floatOffset {
                running: root.visible && (root.isBusyMood || root.hoverPulseActive) && (!root.theme || root.theme.motionMode !== "reduced")
                loops: Animation.Infinite
                NumberAnimation { to: root.mood === "launching" ? -6.0 : -3.5; duration: root.mood === "launching" ? 360 : 580; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.5; duration: root.mood === "launching" ? 360 : 580; easing.type: Easing.InOutSine }
            }

            // One-shot celebratory bounce
            ParallelAnimation {
                id: celebrateAnim
                SequentialAnimation {
                    NumberAnimation { target: mascotImg; property: "floatOffset"; to: -9; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { target: mascotImg; property: "floatOffset"; to: 0; duration: 240; easing.type: Easing.OutBounce }
                }
                SequentialAnimation {
                    NumberAnimation { target: mascotImg; property: "hopRot"; to: 9; duration: 120; easing.type: Easing.OutCubic }
                    NumberAnimation { target: mascotImg; property: "hopRot"; to: -7; duration: 150; easing.type: Easing.InOutSine }
                    NumberAnimation { target: mascotImg; property: "hopRot"; to: 0; duration: 150; easing.type: Easing.OutCubic }
                }
            }
        }

        // Loading / Status Badge (vector Icon, zero emoji bugs)
        Rectangle {
            visible: root.mood !== "idle"
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: -3
            anchors.rightMargin: -3
            height: 18
            width: 18
            radius: 9
            color: "#e60c0e12"
            border.width: 1
            border.color: root.theme ? root.theme.rgba(root.auraColor, 0.55) : "#29ffffff"

            Icon {
                anchors.centerIn: parent
                width: 10
                height: 10
                name: root.mood === "loading" ? "refresh" :
                      (root.mood === "launching" ? "play" :
                      (root.isHappyMood ? "star" :
                      (root.isSadMood ? "shield" : "activity")))
                filled: root.mood === "launching" || root.isHappyMood
                color: root.auraColor

                RotationAnimator on rotation {
                    from: 0; to: 360; duration: 950; loops: Animation.Infinite
                    running: root.visible && root.mood === "loading" && (!root.theme || root.theme.motionMode !== "reduced")
                }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: root.interactive
            enabled: root.interactive
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: {
                if (root.interactive) {
                    root.hoverPulseActive = true
                    hoverStopTimer.restart()
                }
            }
            onExited: {
                root.hoverPulseActive = false
                hoverStopTimer.stop()
            }
            onClicked: {
                var msgs = (root.theme && root.theme.language === "en")
                    ? ["Boo!", "Ready!", "60 FPS", "GG!", "Craft!", "Meow!"]
                    : ["Boo!", "¡Listo!", "60 FPS", "GG!", "¡Craft!", "¡Miaw!"]
                root.reactionText = msgs[root.clickSeq % msgs.length]
                root.clickSeq += 1
                reactionTimer.restart()
                if (!root.theme || !root.theme.isReducedMotion) {
                    celebrateAnim.restart()
                }
                root.mascotTapped()
            }
        }
    }

    Rectangle {
        visible: reactionTimer.running && root.reactionText.length > 0
        x: root.bubblePosition === "right" ? (card.width + 6) : (card.x + (card.width - width) * 0.5)
        y: root.bubblePosition === "bottom"
            ? (card.y + card.height + 6)
            : (root.bubblePosition === "right" ? (card.y + (card.height - height) * 0.5) : (card.y - height - 5))
        height: 21
        width: reactLabel.implicitWidth + 16
        radius: 10.5
        color: root.theme ? root.theme.bgElevated : "#e61d222c"
        border.width: 1
        border.color: root.theme ? root.theme.accentBorder : "#5510b981"
        z: 200

        Text {
            id: reactLabel
            anchors.centerIn: parent
            text: root.reactionText
            color: root.theme ? root.theme.accentHover : "#34d399"
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: 10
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
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.caption
        color: root.theme ? root.theme.textSecondary : "#d1d5db"
        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
        font.pixelSize: 12
    }
}
