import QtQuick

// Brillo radial GPU-composited que sigue el cursor usando el color de acento activo.
// 0% CPU en reposo: la textura del Canvas se rasteriza una sola vez al cambiar el color,
// y mover el mouse solo traslada x/y por GPU.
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
    clip: true
    visible: root.enabledGlow && (!root.theme || !root.theme.isReducedMotion)

    readonly property bool pointerInside: activeOverride || hoverTracker.hovered
    readonly property real px: manualX >= 0 ? manualX : hoverTracker.point.position.x
    readonly property real py: manualY >= 0 ? manualY : hoverTracker.point.position.y

    HoverHandler {
        id: hoverTracker
        enabled: root.enabledGlow && root.manualX < 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.Stylus
    }

    onCustomColorChanged: glowSprite.requestPaint()
    onMaxOpacityChanged: glowSprite.requestPaint()

    Canvas {
        id: glowSprite
        width: root.glowRadius * 2
        height: root.glowRadius * 2
        x: (root.pointerInside ? root.px : root.width * 0.5) - width * 0.5
        y: (root.pointerInside ? root.py : root.height * 0.5) - height * 0.5
        opacity: root.pointerInside ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: root.theme ? root.theme.durFast : 140
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
            }
        }

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var r = width * 0.5
            var c = Qt.color(root.customColor)
            var grad = ctx.createRadialGradient(r, r, 0, r, r, r)
            grad.addColorStop(0.0,  Qt.rgba(c.r, c.g, c.b, root.maxOpacity))
            grad.addColorStop(0.45, Qt.rgba(c.r, c.g, c.b, root.maxOpacity * 0.45))
            grad.addColorStop(0.75, Qt.rgba(c.r, c.g, c.b, root.maxOpacity * 0.12))
            grad.addColorStop(1.0,  Qt.rgba(c.r, c.g, c.b, 0.0))
            ctx.fillStyle = grad
            ctx.fillRect(0, 0, width, height)
        }
    }
}
