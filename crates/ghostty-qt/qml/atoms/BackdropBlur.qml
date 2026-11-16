import QtQuick
import QtQuick.Effects

Item {
    id: root
    property var theme
    property Item sourceItem: null
    property bool active: true
    property real blurAmount: 0.58
    property int blurMax: 28
    property real scrimOpacity: 0.72
    property real cornerRadius: 0

    readonly property bool isGpuRhi: GraphicsInfo.api === GraphicsInfo.OpenGL || GraphicsInfo.api === GraphicsInfo.Vulkan || GraphicsInfo.api === GraphicsInfo.Metal
    readonly property bool useRealBlur: root.active && root.sourceItem !== null && isGpuRhi && (root.theme ? root.theme.backdropMode !== "translucent" : true)

    // Blur real en GPU (Wayland/OpenGL) siguiendo exactamente var(--overlay-scrim-filter)
    ShaderEffectSource {
        id: blurSourceProxy
        anchors.fill: parent
        sourceItem: root.useRealBlur ? root.sourceItem : null
        sourceRect: root.useRealBlur && root.sourceItem ? Qt.rect(root.x, root.y, root.width, root.height) : Qt.rect(0, 0, 0, 0)
        live: root.useRealBlur
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.useRealBlur
        source: blurSourceProxy
        blurEnabled: true
        blur: root.blurAmount
        blurMax: root.blurMax
        autoPaddingEnabled: false
    }

    // Capa de tinte oscuro unificada sobre el blur (o translúcido en software RHI)
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: root.theme
            ? root.theme.rgba(root.theme.bgVoid, root.useRealBlur ? 0.56 : root.scrimOpacity)
            : (root.useRealBlur ? "#8f0c0e12" : "#cc0c0e12")
    }
}
