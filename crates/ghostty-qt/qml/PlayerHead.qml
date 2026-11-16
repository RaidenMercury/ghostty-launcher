import QtQuick

Rectangle {
    id: root
    property string username: "GhostPlayer"
    property string uuid: ""
    property string skinUrl: ""
    width: 28
    height: 28
    radius: 6
    color: "#22000000"
    border.width: 1
    border.color: "#26ffffff"
    clip: true

    readonly property bool hasDirectSkinTexture: skinUrl.indexOf("data:image/") === 0 ||
        (skinUrl.indexOf("http") === 0 && skinUrl.indexOf("mc-heads.net/avatar") < 0)

    readonly property string avatarFallbackUrl: {
        var cleanUuid = (uuid || "").replace(/-/g, "").trim()
        var target = cleanUuid.length >= 16 ? cleanUuid : (username || "Steve")
        return "https://mc-heads.net/avatar/" + encodeURIComponent(target) + "/64"
    }

    Image {
        id: fallbackImg
        anchors.fill: parent
        anchors.margins: 1
        visible: !root.hasDirectSkinTexture || skinCanvas.loadFailed
        source: root.avatarFallbackUrl
        fillMode: Image.PreserveAspectFit
        smooth: false
    }

    Canvas {
        id: skinCanvas
        anchors.fill: parent
        anchors.margins: 1
        visible: root.hasDirectSkinTexture && !loadFailed
        property bool loadFailed: false

        onVisibleChanged: if (visible && root.skinUrl.length > 0) loadImage(root.skinUrl)
        Connections {
            target: root
            function onSkinUrlChanged() {
                skinCanvas.loadFailed = false
                if (root.hasDirectSkinTexture) {
                    skinCanvas.loadImage(root.skinUrl)
                }
                skinCanvas.requestPaint()
            }
        }
        onImageLoaded: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.imageSmoothingEnabled = false
            if (!root.hasDirectSkinTexture || !isImageLoaded(root.skinUrl)) {
                return
            }
            ctx.drawImage(root.skinUrl, 8, 8, 8, 8, 0, 0, width, height)
            ctx.drawImage(root.skinUrl, 40, 8, 8, 8, 0, 0, width, height)
        }
    }
}
