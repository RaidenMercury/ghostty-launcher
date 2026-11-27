import QtQuick

// Brillo radial GPU por ShaderEffect RHI precompilado (.qsb) con SDF redondeado exacto
// y fallback limpio para backend software. 0% CPU en reposo.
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
    readonly property real px: manualX >= 0 ? manualX : (hoverTracker.point.position.x >= 0 ? hoverTracker.point.position.x : width * 0.5)
    readonly property real py: manualY >= 0 ? manualY : (hoverTracker.point.position.y >= 0 ? hoverTracker.point.position.y : height * 0.5)
    readonly property bool gpuRhiReady: GraphicsInfo.api === GraphicsInfo.OpenGL
        || GraphicsInfo.api === GraphicsInfo.Vulkan
        || GraphicsInfo.api === GraphicsInfo.Metal
        || GraphicsInfo.api === GraphicsInfo.Direct3D11

    property real intensity: root.pointerInside ? 1.0 : 0.0
    Behavior on intensity {
        NumberAnimation {
            duration: root.theme ? root.theme.durFast : 140
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
        }
    }

    HoverHandler {
        id: hoverTracker
        enabled: root.enabledGlow && root.manualX < 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.Stylus
    }

    ShaderEffect {
        id: glowShader
        anchors.fill: parent
        visible: root.gpuRhiReady && root.intensity > 0.01 && width > 2 && height > 2 && status !== ShaderEffect.Error
        fragmentShader: "qrc:/qt/qml/com/ghostty/launcher/shaders/pointer_glow.frag.qsb"
        property color glowColor: root.customColor
        property vector2d boxSize: Qt.vector2d(width, height)
        property vector2d pointerPos: Qt.vector2d(root.px, root.py)
        property real glowRadius: Math.max(36, root.glowRadius)
        property real cornerRadius: Math.max(0, root.cornerRadius - 0.5)
        property real maxOpacity: root.maxOpacity
        property real intensity: root.intensity
    }

    // Fallback ligero para entornos software/VM sin aceleración RHI
    Rectangle {
        anchors.fill: parent
        visible: (!root.gpuRhiReady || glowShader.status === ShaderEffect.Error) && root.intensity > 0.01
        radius: root.cornerRadius
        color: {
            var c = Qt.color(root.customColor)
            return Qt.rgba(c.r, c.g, c.b, root.maxOpacity * 0.35 * root.intensity)
        }
    }
}
