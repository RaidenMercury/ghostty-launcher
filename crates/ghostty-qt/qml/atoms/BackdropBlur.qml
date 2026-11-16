import QtQuick

// Scrim cristalino unificado. El desenfoque GPU en vivo se aplica 1:1 en Main.qml sobre la escena completa
// para evitar desfases o copias fantasmas de ShaderEffectSource entre modales.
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
    readonly property bool useRealBlur: root.active && isGpuRhi && (root.theme ? root.theme.backdropMode !== "translucent" : true)

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: root.theme
            ? root.theme.rgba(root.theme.bgVoid, root.useRealBlur ? 0.62 : root.scrimOpacity)
            : (root.useRealBlur ? "#9e0c0e12" : "#cc0c0e12")
    }
}
