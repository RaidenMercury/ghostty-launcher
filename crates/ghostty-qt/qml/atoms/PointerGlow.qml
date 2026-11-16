import QtQuick

// Brillo radial GPU-friendly con recorte redondeado exacto por Canvas arcTo.
// Imposible filtrar brillo hacia esquinas cuadradas exteriores. 0% CPU en reposo.
Item {
    id: root
    property var theme
    property bool enabledGlow: true
    property real glowRadius: 88
    property real maxOpacity: 0.22
    property color customColor: root.theme ? root.theme.accent : "#10b981"
    property real cornerRadius: 10
    property bool activeOverride: false
    property real manualX: -1
    property real manualY: -1

    anchors.fill: parent
    visible: root.enabledGlow && (!root.theme || !root.theme.isReducedMotion)

    readonly property bool pointerInside: activeOverride || hoverTracker.hovered
    readonly property real px: manualX >= 0 ? manualX : hoverTracker.point.position.x
    readonly property real py: manualY >= 0 ? manualY : hoverTracker.point.position.y

    HoverHandler {
        id: hoverTracker
        enabled: root.enabledGlow && root.manualX < 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.Stylus
    }

    onPxChanged: if (pointerInside) glowCanvas.requestPaint()
    onPyChanged: if (pointerInside) glowCanvas.requestPaint()
    onPointerInsideChanged: if (pointerInside) glowCanvas.requestPaint()
    onCustomColorChanged: if (pointerInside) glowCanvas.requestPaint()
    onCornerRadiusChanged: if (pointerInside) glowCanvas.requestPaint()

    Canvas {
        id: glowCanvas
        anchors.fill: parent
        visible: opacity > 0.01
        opacity: root.pointerInside ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: root.theme ? root.theme.durFast : 140
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
            }
        }

        function traceRounded(ctx, x, y, w, h, r) {
            var rad = Math.max(0, Math.min(r, Math.min(w, h) * 0.5))
            ctx.beginPath()
            ctx.moveTo(x + rad, y)
            ctx.lineTo(x + w - rad, y)
            ctx.arcTo(x + w, y, x + w, y + rad, rad)
            ctx.lineTo(x + w, y + h - rad)
            ctx.arcTo(x + w, y + h, x + w - rad, y + h, rad)
            ctx.lineTo(x + rad, y + h)
            ctx.arcTo(x, y + h, x, y + h - rad, rad)
            ctx.lineTo(x, y + rad)
            ctx.arcTo(x, y, x + rad, y, rad)
            ctx.closePath()
        }

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (width <= 2 || height <= 2) return

            ctx.save()
            traceRounded(ctx, 0.5, 0.5, width - 1, height - 1, Math.max(0, root.cornerRadius - 0.5))
            ctx.clip()

            var cx = root.px >= 0 ? root.px : width * 0.5
            var cy = root.py >= 0 ? root.py : height * 0.5
            var r = Math.max(36, root.glowRadius)
            var c = Qt.color(root.customColor)
            var grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, r)
            grad.addColorStop(0.0,  Qt.rgba(c.r, c.g, c.b, root.maxOpacity))
            grad.addColorStop(0.45, Qt.rgba(c.r, c.g, c.b, root.maxOpacity * 0.45))
            grad.addColorStop(0.78, Qt.rgba(c.r, c.g, c.b, root.maxOpacity * 0.12))
            grad.addColorStop(1.0,  Qt.rgba(c.r, c.g, c.b, 0.0))
            ctx.fillStyle = grad
            ctx.fillRect(0, 0, width, height)
            ctx.restore()
        }
    }
}
