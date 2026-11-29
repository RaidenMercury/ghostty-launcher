import QtQuick

// Fondo atmosférico GPU: resplandor neón radial real + iconos de instancia animados (sin línea superior ni círculos duros)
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

    readonly property bool ambientOn: !root.theme || root.theme.ambientArtworkEnabled
    readonly property bool isGpuRhi: GraphicsInfo.api === GraphicsInfo.OpenGL
        || GraphicsInfo.api === GraphicsInfo.Vulkan
        || GraphicsInfo.api === GraphicsInfo.Metal
        || GraphicsInfo.api === GraphicsInfo.Direct3D11
    readonly property bool animRunning: root.visible && root.active && ambientOn && (!root.theme || !root.theme.isReducedMotion)

    readonly property var orbs: [
        { bx: 0.12, by: 0.24, vx:  0.030, vy:  0.020, size: 78,  alpha: 0.11, phase: 0.2, vrot:  0.026 },
        { bx: 0.34, by: 0.66, vx: -0.024, vy:  0.026, size: 102, alpha: 0.13, phase: 1.5, vrot: -0.022 },
        { bx: 0.56, by: 0.28, vx:  0.026, vy: -0.022, size: 70,  alpha: 0.10, phase: 2.8, vrot:  0.028 },
        { bx: 0.78, by: 0.70, vx: -0.028, vy: -0.019, size: 112, alpha: 0.14, phase: 4.1, vrot: -0.021 },
        { bx: 0.24, by: 0.78, vx:  0.031, vy: -0.018, size: 86,  alpha: 0.12, phase: 5.7, vrot: -0.025 }
    ]

    FrameAnimation {
        running: root.animRunning && root.isGpuRhi
        onTriggered: root.phase += frameTime * 1.15
    }

    Timer {
        interval: 34
        running: root.animRunning && !root.isGpuRhi
        repeat: true
        onTriggered: root.phase += 0.039
    }

    // Base oscura del Hero
    Rectangle {
        anchors.fill: parent
        radius: 14
        color: root.theme ? root.theme.bgSurface : "#12151b"
    }

    // Resplandor neón radial suave a la izquierda
    Canvas {
        id: heroNeonLeft
        visible: root.ambientOn
        width: Math.max(380, root.width * 0.74)
        height: Math.max(340, root.height * 1.2)
        readonly property real t: root.phase * 0.85
        x: root.width * (0.20 + Math.sin(t * 0.65) * 0.05) - width * 0.5
        y: root.height * (0.20 + Math.cos(t * 0.45) * 0.06) - height * 0.5
        property color accentCol: root.theme ? root.theme.accent : "#10b981"
        onAccentColChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width * 0.5
            var cy = height * 0.5
            var r = Math.min(width, height) * 0.5
            var g = ctx.createRadialGradient(cx, cy, 4, cx, cy, r)
            var c = Qt.color(accentCol)
            g.addColorStop(0.0, Qt.rgba(c.r, c.g, c.b, 0.26))
            g.addColorStop(0.45, Qt.rgba(c.r, c.g, c.b, 0.09))
            g.addColorStop(1.0, "transparent")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }

    // Segundo resplandor asimétrico a la derecha (detrás del personaje 3D)
    Canvas {
        id: heroNeonRight
        visible: root.ambientOn
        width: Math.max(340, root.width * 0.52)
        height: Math.max(320, root.height * 1.15)
        readonly property real t: root.phase * 0.85
        x: root.width * (0.82 + Math.cos(t * 0.55) * 0.04) - width * 0.5
        y: root.height * (0.38 + Math.sin(t * 0.70) * 0.05) - height * 0.5
        property color accentCol: root.theme ? root.theme.accentHover : "#34d399"
        onAccentColChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width * 0.5
            var cy = height * 0.5
            var r = Math.min(width, height) * 0.5
            var g = ctx.createRadialGradient(cx, cy, 2, cx, cy, r)
            var c = Qt.color(accentCol)
            g.addColorStop(0.0, Qt.rgba(c.r, c.g, c.b, 0.22))
            g.addColorStop(0.50, Qt.rgba(c.r, c.g, c.b, 0.06))
            g.addColorStop(1.0, "transparent")
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }

    // Iconos de instancia flotando en movimiento continuo (estilo WebKit)
    Repeater {
        model: root.orbs
        delegate: Image {
            required property var modelData
            visible: root.ambientOn && status === Image.Ready
            source: root.resolvedIconUrl
            width: modelData.size
            height: modelData.size
            fillMode: Image.PreserveAspectFit
            smooth: true
            asynchronous: true
            cache: true
            opacity: modelData.alpha
            readonly property real t: root.phase * 0.85
            readonly property real ox: ((modelData.bx + t * modelData.vx + Math.sin(t + modelData.phase) * 0.07) % 1.08 + 1.08) % 1.08 - 0.04
            readonly property real oy: ((modelData.by + t * modelData.vy + Math.cos(t * 0.85 + modelData.phase) * 0.08) % 1.12 + 1.12) % 1.12 - 0.06
            x: ox * root.width - width * 0.5
            y: oy * root.height - height * 0.5
            rotation: (modelData.phase * 0.4 + root.phase * modelData.vrot * 18) * 57.29578
        }
    }

    // Degradado vertical suave hacia bgSurface
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.62; color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.50) : "#8012151b" }
            GradientStop { position: 1.0; color: root.theme ? root.theme.bgSurface : "#12151b" }
        }
    }
}
