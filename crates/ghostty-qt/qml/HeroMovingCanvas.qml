import QtQuick

Item {
    id: root
    property var theme
    property string iconSource: "minecraft"
    property bool active: true
    clip: true

    property real phase: 0.0

    Timer {
        interval: 40
        running: root.visible && root.active && (!root.theme || root.theme.motionMode !== "reduced")
        repeat: true
        onTriggered: {
            root.phase += 0.04
            orbsCanvas.requestPaint()
        }
    }

    Canvas {
        id: orbsCanvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height
            if (w <= 0 || h <= 0) return

            var bgVoid = root.theme ? root.theme.bgVoid : "#0c0e12"
            var bgSurface = root.theme ? root.theme.bgSurface : "#14171e"
            var accent = root.theme ? root.theme.accent : "#10b981"

            ctx.fillStyle = bgVoid
            ctx.fillRect(0, 0, w, h)

            var colors = [
                accent,
                "#3b82f6",
                "#14b8a6",
                "#f59e0b",
                accent
            ]
            for (var i = 0; i < colors.length; i++) {
                var t = root.phase * (0.45 + i * 0.12) + i * 1.4
                var cx = w * (0.2 + 0.16 * i) + Math.cos(t) * (w * 0.12)
                var cy = h * (0.32 + (i % 2) * 0.25) + Math.sin(t * 0.85) * (h * 0.18)
                var rad = Math.max(w, h) * (0.28 + (i % 3) * 0.06)
                var g = ctx.createRadialGradient(cx, cy, 0, cx, cy, rad)
                var c = Qt.color(colors[i])
                g.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.22))
                g.addColorStop(0.55, Qt.rgba(c.r, c.g, c.b, 0.07))
                g.addColorStop(1, "rgba(0,0,0,0)")
                ctx.fillStyle = g
                ctx.beginPath()
                ctx.arc(cx, cy, rad, 0, Math.PI * 2)
                ctx.fill()
            }

            var scrim = ctx.createLinearGradient(0, 0, 0, h)
            var sCol = Qt.color(bgSurface)
            scrim.addColorStop(0, Qt.rgba(sCol.r, sCol.g, sCol.b, 0.10))
            scrim.addColorStop(0.62, Qt.rgba(sCol.r, sCol.g, sCol.b, 0.58))
            scrim.addColorStop(1.0, Qt.rgba(sCol.r, sCol.g, sCol.b, 0.98))
            ctx.fillStyle = scrim
            ctx.fillRect(0, 0, w, h)
        }
    }

    InstanceIcon {
        visible: !root.theme || root.theme.ambientArtworkEnabled
        width: 190
        height: 190
        anchors.right: parent.right
        anchors.rightMargin: 64
        anchors.verticalCenter: parent.verticalCenter
        iconSource: root.iconSource
        opacity: 0.11
        rotation: Math.sin(root.phase * 0.5) * 6
        scale: 1.0 + Math.cos(root.phase * 0.4) * 0.04
    }
}
