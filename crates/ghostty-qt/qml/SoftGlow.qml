import QtQuick

// Sombra / glow analítico GPU via ShaderEffect SDF (0 Canvas FBOs, 0 RAM Cairo)
// con fallback ultra ligero para renderizadores por software.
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
    readonly property bool gpuRhiReady: GraphicsInfo.api === GraphicsInfo.OpenGL
        || GraphicsInfo.api === GraphicsInfo.Vulkan
        || GraphicsInfo.api === GraphicsInfo.Metal
        || GraphicsInfo.api === GraphicsInfo.Direct3D11

    opacity: root.shadowOnly ? 1.0 : root.glowOpacity
    Behavior on opacity {
        NumberAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] }
    }

    ShaderEffect {
        id: glowShader
        visible: root.visible && root.gpuRhiReady && root.width > 2 && root.height > 2 && status !== ShaderEffect.Error
        x: -root.pad
        y: -root.pad
        width: root.width + root.pad * 2
        height: root.height + root.pad * 2
        fragmentShader: "qrc:/qt/qml/com/ghostty/launcher/shaders/soft_glow.frag.qsb"
        property color effectColor: root.shadowOnly ? root.shadowColor : root.glowColor
        property vector2d totalSize: Qt.vector2d(width, height)
        property vector2d boxSize: Qt.vector2d(root.width, root.height)
        property real cornerRadius: root.radius
        property real blurPx: root.effectiveBlurPx
        property real offsetY: root.shadowOnly ? root.shadowOffsetY : 4.0
        property real spread: root.spread
    }

    // Fallback ultra ligero sin FBOs para entorno software/offscreen (doble capa suave sin bordes duros)
    Rectangle {
        visible: root.visible && (!root.gpuRhiReady || glowShader.status === ShaderEffect.Error) && root.width > 2 && root.height > 2
        x: -Math.round(root.pad * 0.34)
        y: (root.shadowOnly ? Math.round(root.shadowOffsetY * 0.36) : 2) - Math.round(root.pad * 0.28)
        width: root.width + Math.round(root.pad * 0.68)
        height: root.height + Math.round(root.pad * 0.68)
        radius: root.radius + Math.round(root.pad * 0.34)
        color: {
            var c = Qt.color(root.shadowOnly ? root.shadowColor : root.glowColor)
            return Qt.rgba(c.r, c.g, c.b, root.shadowOnly ? c.a * 0.11 : 0.12)
        }
        Rectangle {
            anchors.centerIn: parent
            width: root.width + Math.round(root.pad * 0.32)
            height: root.height + Math.round(root.pad * 0.32)
            radius: root.radius + Math.round(root.pad * 0.16)
            color: {
                var c = Qt.color(root.shadowOnly ? root.shadowColor : root.glowColor)
                return Qt.rgba(c.r, c.g, c.b, root.shadowOnly ? c.a * 0.14 : 0.14)
            }
        }
    }
}
