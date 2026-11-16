import QtQuick

// Sombra discreta estilo WebKit (box-shadow: 0 12px 26px -10px rgba(0,0,0,0.72) y glow acento sutil)
Item {
    id: root
    property color glowColor: "#10b981"
    property real glowOpacity: 0.22
    property real radius: 12
    property int spread: 0
    property int blurMax: 22
    property real blurAmount: 0.85
    property bool shadowOnly: true
    property color shadowColor: "#b8000000"
    property real shadowBlur: 0.78
    property real shadowOffsetY: 8

    readonly property int effectiveBlurPx: root.shadowOnly
        ? Math.max(8, Math.min(34, Math.round(root.shadowBlur * 28)))
        : Math.max(6, Math.min(24, Math.round(root.blurMax * root.blurAmount)))
    readonly property int pad: Math.ceil(effectiveBlurPx * 1.45 + Math.abs(root.shadowOffsetY) + root.spread + 6)
    readonly property int ds: effectiveBlurPx >= 14 ? 4 : 2
    property bool _needsPaint: true

    function requestShadowPaint() {
        _needsPaint = true
        if (root.visible && shadowCanvas.available && root.width > 1 && root.height > 1) {
            shadowCanvas.requestPaint()
        }
    }

    opacity: root.shadowOnly ? 1.0 : root.glowOpacity
    Behavior on opacity {
        NumberAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] }
    }

    onVisibleChanged: if (visible && _needsPaint) requestShadowPaint()
    onWidthChanged: requestShadowPaint()
    onHeightChanged: requestShadowPaint()
    onRadiusChanged: requestShadowPaint()
    onGlowColorChanged: requestShadowPaint()
    onShadowColorChanged: requestShadowPaint()
    onShadowOnlyChanged: requestShadowPaint()

    Canvas {
        id: shadowCanvas
        x: -root.pad
        y: -root.pad
        width: Math.max(2, Math.ceil((root.width + root.pad * 2) / root.ds))
        height: Math.max(2, Math.ceil((root.height + root.pad * 2) / root.ds))
        scale: root.ds
        transformOrigin: Item.TopLeft
        smooth: true
        antialiasing: true
        renderStrategy: Canvas.Cooperative

        onAvailableChanged: if (available && root.visible) root.requestShadowPaint()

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
            root._needsPaint = false
            var ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (root.width <= 1 || root.height <= 1) return

            var d = root.ds
            var rw = (root.width + root.spread * 2) / d
            var rh = (root.height + root.spread * 2) / d
            var rx = (root.pad - root.spread) / d
            var ry = (root.pad - root.spread) / d
            var rr = (root.radius + root.spread) / d

            ctx.save()
            ctx.shadowColor = root.shadowOnly ? root.shadowColor : root.glowColor
            ctx.shadowBlur = Math.max(2, root.effectiveBlurPx / d)
            ctx.shadowOffsetX = 0
            ctx.shadowOffsetY = (root.shadowOnly ? root.shadowOffsetY : 4) / d
            ctx.fillStyle = root.shadowOnly ? "#ff000000" : root.glowColor
            traceRounded(ctx, rx, ry, rw, rh, rr)
            ctx.fill()
            ctx.restore()

            var inset = 0.75 / d
            ctx.save()
            ctx.globalCompositeOperation = "destination-out"
            ctx.shadowColor = "transparent"
            ctx.shadowBlur = 0
            ctx.shadowOffsetX = 0
            ctx.shadowOffsetY = 0
            ctx.fillStyle = "#ffffffff"
            traceRounded(ctx, rx + inset, ry + inset, Math.max(1, rw - inset * 2), Math.max(1, rh - inset * 2), rr)
            ctx.fill()
            ctx.restore()
        }
    }
}
