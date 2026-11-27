import QtQuick

// Fondo animado GPU 100% declarativo (cero repintados Canvas en CPU cada 34 ms)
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
        { bx: 0.14, by: 0.25, vx:  0.026, vy:  0.017, size: 66, alpha: 0.12, phase: 0.2, vrot:  0.022 },
        { bx: 0.34, by: 0.62, vx: -0.021, vy:  0.024, size: 88, alpha: 0.15, phase: 1.4, vrot: -0.019 },
        { bx: 0.52, by: 0.28, vx:  0.023, vy: -0.020, size: 60, alpha: 0.11, phase: 2.7, vrot:  0.026 },
        { bx: 0.68, by: 0.72, vx: -0.025, vy: -0.018, size: 94, alpha: 0.16, phase: 3.9, vrot: -0.020 },
        { bx: 0.85, by: 0.22, vx: -0.019, vy:  0.022, size: 72, alpha: 0.13, phase: 5.1, vrot:  0.024 },
        { bx: 0.24, by: 0.78, vx:  0.028, vy: -0.016, size: 76, alpha: 0.14, phase: 6.2, vrot: -0.025 }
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

    // Fondo base redondeado en top
    Rectangle {
        anchors.fill: parent
        radius: 14
        color: root.theme ? root.theme.bgSurface : "#12151b"
    }

    // Dos glows suaves puramente GPU contenidos dentro del alto del banner (cero cortes horizontales)
    Rectangle {
        readonly property real t: root.phase * 0.85
        width: Math.min(root.width * 0.72, root.height * 0.96)
        height: width
        radius: width * 0.5
        x: root.width * (0.24 + Math.sin(t * 0.7) * 0.07) - width * 0.5
        y: root.height * (0.28 + Math.cos(t * 0.5) * 0.07) - height * 0.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.theme ? root.theme.rgba(root.theme.accent, 0.25) : "#4010b981" }
            GradientStop { position: 0.52; color: root.theme ? root.theme.rgba(root.theme.accent, 0.07) : "#1210b981" }
            GradientStop { position: 0.92; color: "transparent" }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Rectangle {
        readonly property real t: root.phase * 0.85
        width: Math.min(260, root.height * 0.88)
        height: width
        radius: width * 0.5
        x: root.width * (0.78 + Math.cos(t * 0.6) * 0.06) - width * 0.5
        y: root.height * (0.38 + Math.sin(t * 0.8) * 0.06) - height * 0.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.theme ? root.theme.rgba(root.theme.accent, 0.19) : "#3010b981" }
            GradientStop { position: 0.55; color: root.theme ? root.theme.rgba(root.theme.accent, 0.05) : "#0d10b981" }
            GradientStop { position: 0.92; color: "transparent" }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // 6 copias flotantes de icono gestionadas directamente por SceneGraph GPU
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
            readonly property real ox: ((modelData.bx + t * modelData.vx + Math.sin(t + modelData.phase) * 0.06) % 1.08 + 1.08) % 1.08 - 0.04
            readonly property real oy: ((modelData.by + t * modelData.vy + Math.cos(t * 0.85 + modelData.phase) * 0.07) % 1.12 + 1.12) % 1.12 - 0.06
            x: ox * root.width - width * 0.5
            y: oy * root.height - height * 0.5
            rotation: (modelData.phase * 0.4 + root.phase * modelData.vrot * 16) * 57.29578
        }
    }

    // Artwork focal grande a la derecha
    Image {
        visible: root.ambientOn && status === Image.Ready
        source: root.resolvedIconUrl
        readonly property real heroSize: Math.min(240, Math.max(170, root.height * 0.94))
        readonly property real t: root.phase * 0.85
        width: heroSize
        height: heroSize
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: true
        cache: true
        opacity: 0.16
        x: root.width * 0.82 - width * 0.5
        y: root.height * 0.48 + Math.sin(t * 1.15) * 9 - height * 0.5
        rotation: Math.sin(t * 0.75) * 4.2
    }

    // Degradado vertical final hacia bgSurface 100% opaco antes del borde inferior
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.06) : "#0f12151b" }
            GradientStop { position: 0.52; color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.50) : "#8012151b" }
            GradientStop { position: 0.84; color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.90) : "#e612151b" }
            GradientStop { position: 1.0; color: root.theme ? root.theme.bgSurface : "#12151b" }
        }
    }
}
