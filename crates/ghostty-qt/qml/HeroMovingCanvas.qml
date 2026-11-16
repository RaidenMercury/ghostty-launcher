import QtQuick

Item {
    id: root
    property var theme
    property string iconSource: "minecraft"
    property bool active: true
    clip: true

    property real phase: 0.0

    readonly property string resolvedIconUrl: {
        var raw = (iconSource || "").trim()
        if (!raw || raw === "minecraft" || raw === "default" || raw === "grass" || raw === "cube" ||
            raw === "fabric" || raw === "forge" || raw === "neoforge" || raw === "quilt" ||
            raw === "vanilla" || raw === "horizon" || raw === "/minecraft-icon.png") {
            return "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png"
        }
        if (raw === "ghostty" || raw === "/ghostty.png") {
            return "qrc:/qt/qml/com/ghostty/launcher/assets/ghostty.png"
        }
        if (raw.indexOf("/icons/minecraft/") === 0) {
            return "qrc:/qt/qml/com/ghostty/launcher" + raw
        }
        if (raw.indexOf("http://") === 0 || raw.indexOf("https://") === 0 ||
            raw.indexOf("data:image/") === 0 || raw.indexOf("file://") === 0 ||
            raw.indexOf("qrc:") === 0) {
            return raw
        }
        if (raw.indexOf("/") === 0) {
            return "file://" + raw
        }
        return "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png"
    }

    readonly property var orbs: [
        { bx: 0.14, by: 0.25, vx:  0.012, vy:  0.008, size: 64, alpha: 0.09, phase: 0.2, vrot:  0.009 },
        { bx: 0.34, by: 0.62, vx: -0.009, vy:  0.011, size: 86, alpha: 0.11, phase: 1.4, vrot: -0.007 },
        { bx: 0.52, by: 0.28, vx:  0.010, vy: -0.009, size: 58, alpha: 0.08, phase: 2.7, vrot:  0.012 },
        { bx: 0.68, by: 0.72, vx: -0.011, vy: -0.008, size: 92, alpha: 0.12, phase: 3.9, vrot: -0.008 },
        { bx: 0.85, by: 0.22, vx: -0.008, vy:  0.010, size: 70, alpha: 0.09, phase: 5.1, vrot:  0.010 },
        { bx: 0.24, by: 0.78, vx:  0.013, vy: -0.007, size: 74, alpha: 0.10, phase: 6.2, vrot: -0.011 }
    ]

    onResolvedIconUrlChanged: {
        heroCanvas.loadImage(resolvedIconUrl)
        heroCanvas.requestPaint()
    }

    Connections {
        target: root.theme
        function onAccentChanged() { heroCanvas.requestPaint() }
        function onPresetChanged() { heroCanvas.requestPaint() }
        function onAmbientArtworkEnabledChanged() { heroCanvas.requestPaint() }
    }

    Timer {
        interval: 34
        running: root.visible && root.active && (!root.theme || (root.theme.ambientArtworkEnabled && root.theme.motionMode !== "reduced"))
        repeat: true
        onTriggered: {
            root.phase += 0.032
            heroCanvas.requestPaint()
        }
    }

    Canvas {
        id: heroCanvas
        anchors.fill: parent
        Component.onCompleted: loadImage(root.resolvedIconUrl)
        onImageLoaded: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = width
            var h = height
            if (w <= 0 || h <= 0) return

            // Clip drawing strictly to the hero card's top rounded corners (radius 18)
            var cr = Math.min(18, w * 0.5, h * 0.5)
            ctx.beginPath()
            ctx.moveTo(0, h)
            ctx.lineTo(0, cr)
            ctx.arcTo(0, 0, cr, 0, cr)
            ctx.lineTo(w - cr, 0)
            ctx.arcTo(w, 0, w, cr, cr)
            ctx.lineTo(w, h)
            ctx.closePath()
            ctx.clip()

            var bgVoid = root.theme ? root.theme.bgVoid : "#0c0e12"
            var bgSurface = root.theme ? root.theme.bgSurface : "#14171e"
            var accent = root.theme ? Qt.color(root.theme.accent) : Qt.color("#10b981")

            ctx.fillStyle = bgVoid
            ctx.fillRect(0, 0, w, h)

            // Primary theme-accent ambient glow (matching WebKit HeroMovingCanvas 1:1)
            var t = root.phase * 0.45
            var gx1 = w * (0.24 + Math.sin(t * 0.7) * 0.06)
            var gy1 = h * (0.30 + Math.cos(t * 0.5) * 0.08)
            var gr1 = Math.max(w, h) * 0.72
            var grad1 = ctx.createRadialGradient(gx1, gy1, 8, gx1, gy1, gr1)
            grad1.addColorStop(0.0, Qt.rgba(accent.r, accent.g, accent.b, 0.25))
            grad1.addColorStop(0.5, Qt.rgba(accent.r, accent.g, accent.b, 0.08))
            grad1.addColorStop(1.0, "rgba(0,0,0,0)")
            ctx.fillStyle = grad1
            ctx.fillRect(0, 0, w, h)

            // Secondary theme-accent glow on the right
            var gx2 = w * (0.78 + Math.cos(t * 0.6) * 0.05)
            var gy2 = h * (0.58 + Math.sin(t * 0.8) * 0.07)
            var gr2 = h * 0.88
            var grad2 = ctx.createRadialGradient(gx2, gy2, 6, gx2, gy2, gr2)
            grad2.addColorStop(0.0, Qt.rgba(accent.r, accent.g, accent.b, 0.18))
            grad2.addColorStop(0.55, Qt.rgba(accent.r, accent.g, accent.b, 0.05))
            grad2.addColorStop(1.0, "rgba(0,0,0,0)")
            ctx.fillStyle = grad2
            ctx.fillRect(0, 0, w, h)

            var hasImg = isImageLoaded(root.resolvedIconUrl)
            var ambientOn = !root.theme || root.theme.ambientArtworkEnabled

            // 6 Floating, Slowly Rotating Instance Icon Copies
            if (ambientOn) {
                for (var i = 0; i < root.orbs.length; i++) {
                    var o = root.orbs[i]
                    var ox = ((o.bx + t * o.vx + Math.sin(t + o.phase) * 0.04) % 1.08 + 1.08) % 1.08 - 0.04
                    var oy = ((o.by + t * o.vy + Math.cos(t * 0.8 + o.phase) * 0.05) % 1.12 + 1.12) % 1.12 - 0.06
                    var px = ox * w
                    var py = oy * h
                    var rot = o.phase * 0.4 + root.phase * o.vrot * 12

                    ctx.save()
                    ctx.translate(px, py)
                    ctx.rotate(rot)
                    if (hasImg) {
                        ctx.globalAlpha = o.alpha
                        ctx.drawImage(root.resolvedIconUrl, -o.size * 0.5, -o.size * 0.5, o.size, o.size)
                    } else {
                        var cg = ctx.createRadialGradient(0, 0, 0, 0, 0, o.size * 0.5)
                        cg.addColorStop(0, Qt.rgba(accent.r, accent.g, accent.b, 0.22))
                        cg.addColorStop(1, "rgba(0,0,0,0)")
                        ctx.fillStyle = cg
                        ctx.beginPath()
                        ctx.arc(0, 0, o.size * 0.5, 0, Math.PI * 2)
                        ctx.fill()
                    }
                    ctx.restore()
                }

                // Large Focal Swaying Instance Artwork on the Right (matching Cherry Blossom WebKit)
                if (hasImg) {
                    var heroW = Math.min(250, Math.max(175, h * 0.96))
                    var bobY = Math.sin(t * 1.1) * 6
                    ctx.save()
                    ctx.translate(w * 0.82, h * 0.48 + bobY)
                    ctx.rotate(Math.sin(t * 0.7) * 0.06)
                    ctx.globalAlpha = 0.14
                    ctx.drawImage(root.resolvedIconUrl, -heroW * 0.5, -heroW * 0.5, heroW, heroW)
                    ctx.restore()
                }
            }

            // Subtle Accent Wave Horizon Line
            ctx.save()
            ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, 0.12)
            ctx.lineWidth = 1
            ctx.beginPath()
            for (var x = 0; x <= w; x += 28) {
                var wy = h * 0.72 + Math.sin(x * 0.012 + t * 1.5) * 9 + Math.cos(x * 0.006 - t) * 5
                if (x === 0) ctx.moveTo(x, wy)
                else ctx.lineTo(x, wy)
            }
            ctx.stroke()
            ctx.restore()

            // Vertical Gradient Fade into bgSurface
            var sCol = Qt.color(bgSurface)
            var scrim = ctx.createLinearGradient(0, 0, 0, h)
            scrim.addColorStop(0.0, Qt.rgba(sCol.r, sCol.g, sCol.b, 0.08))
            scrim.addColorStop(0.62, Qt.rgba(sCol.r, sCol.g, sCol.b, 0.56))
            scrim.addColorStop(1.0, Qt.rgba(sCol.r, sCol.g, sCol.b, 0.98))
            ctx.fillStyle = scrim
            ctx.fillRect(0, 0, w, h)
        }
    }
}
