import QtQuick

Item {
    id: root
    property color glowColor: "#10b981"
    property real glowOpacity: 0.45
    property real radius: 14
    property int spread: 2
    property int blurMax: 36
    property real blurAmount: 0.92
    property bool shadowOnly: false
    property color shadowColor: "#cc000000"
    property real shadowBlur: 0.85
    property real shadowOffsetY: 8

    readonly property bool isSoftwareRhi: GraphicsInfo.api === GraphicsInfo.Software
    readonly property int effectiveBlurPx: root.shadowOnly
        ? Math.max(8, Math.min(48, Math.round(root.shadowBlur * 36)))
        : Math.max(6, Math.min(48, Math.round(root.blurMax * root.blurAmount)))
    readonly property int pad: Math.ceil(effectiveBlurPx * 1.45 + Math.abs(root.shadowOffsetY) + root.spread + 10)
    readonly property int ds: effectiveBlurPx >= 16 ? 4 : 2
    property bool _needsPaint: true

    function requestGlowPaint() {
        _needsPaint = true
        if (root.visible && glowCanvas.available && root.width > 1 && root.height > 1) {
            glowCanvas.requestPaint()
        }
    }

    opacity: root.shadowOnly ? 1.0 : root.glowOpacity
    Behavior on opacity {
        NumberAnimation {
            duration: 180
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.16, 1.0, 0.3, 1.0]
        }
    }

    // Paint lazily ONLY while actually visible and only on geometry/palette change (0% idle CPU)
    onVisibleChanged: if (visible && _needsPaint) requestGlowPaint()
    onWidthChanged: requestGlowPaint()
    onHeightChanged: requestGlowPaint()
    onRadiusChanged: requestGlowPaint()
    onSpreadChanged: requestGlowPaint()
    onGlowColorChanged: requestGlowPaint()
    onShadowColorChanged: requestGlowPaint()
    onShadowOnlyChanged: requestGlowPaint()
    onEffectiveBlurPxChanged: requestGlowPaint()

    Canvas {
        id: glowCanvas
        x: -root.pad
        y: -root.pad
        width: Math.max(2, Math.ceil((root.width + root.pad * 2) / root.ds))
        height: Math.max(2, Math.ceil((root.height + root.pad * 2) / root.ds))
        scale: root.ds
        transformOrigin: Item.TopLeft
        smooth: true
        antialiasing: true
        renderStrategy: Canvas.Cooperative

        onAvailableChanged: {
            if (available && root.visible) root.requestGlowPaint()
        }

        function traceRoundedRect(ctx, x, y, w, h, r) {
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
            var blurScaled = Math.max(2, root.effectiveBlurPx / d)

            if (root.shadowOnly) {
                ctx.save()
                ctx.shadowColor = root.shadowColor
                ctx.shadowBlur = blurScaled
                ctx.shadowOffsetX = 0
                ctx.shadowOffsetY = root.shadowOffsetY / d
                ctx.fillStyle = "#ff000000"
                traceRoundedRect(ctx, rx, ry, rw, rh, rr)
                ctx.fill()
                ctx.restore()
            } else {
                // Wide ambient bloom matching CSS box-shadow glow
                ctx.save()
                ctx.globalAlpha = 0.72
                ctx.shadowColor = root.glowColor
                ctx.shadowBlur = blurScaled
                ctx.shadowOffsetX = 0
                ctx.shadowOffsetY = 0
                ctx.fillStyle = root.glowColor
                traceRoundedRect(ctx, rx, ry, rw, rh, rr)
                ctx.fill()
                ctx.restore()

                // Tight specular rim bloom near the element contour
                ctx.save()
                ctx.globalAlpha = 0.85
                ctx.shadowColor = root.glowColor
                ctx.shadowBlur = Math.max(1.5, blurScaled * 0.34)
                ctx.shadowOffsetX = 0
                ctx.shadowOffsetY = 0
                ctx.fillStyle = root.glowColor
                traceRoundedRect(ctx, rx, ry, rw, rh, rr)
                ctx.fill()
                ctx.restore()
            }

            // Erase the solid interior emitter so only the exterior halo/shadow remains
            var inset = 0.75 / d
            ctx.save()
            ctx.globalCompositeOperation = "destination-out"
            ctx.shadowColor = "transparent"
            ctx.shadowBlur = 0
            ctx.shadowOffsetX = 0
            ctx.shadowOffsetY = 0
            ctx.fillStyle = "#ffffffff"
            traceRoundedRect(ctx, rx + inset, ry + inset, Math.max(1, rw - inset * 2), Math.max(1, rh - inset * 2), rr)
            ctx.fill()
            ctx.restore()
        }
    }
}
