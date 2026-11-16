import QtQuick

Rectangle {
    id: root
    property var theme
    property string username: "GhostPlayer"
    property string uuid: ""
    property string skinUrl: ""
    width: 28
    height: 28
    radius: width * 0.5
    color: "#33000000"
    border.width: 0
    clip: true

    readonly property bool hasDirectSkinTexture: skinUrl.indexOf("data:image/") === 0 ||
        (skinUrl.indexOf("http") === 0 && skinUrl.indexOf("mc-heads.net/avatar") < 0)

    readonly property string avatarFallbackUrl: {
        var cleanUuid = (uuid || "").replace(/-/g, "").trim()
        var target = cleanUuid.length >= 16 ? cleanUuid : (username || "Steve")
        return "https://mc-heads.net/avatar/" + encodeURIComponent(target) + "/64"
    }

    readonly property string steveSkinUrl: "qrc:/qt/qml/com/ghostty/launcher/assets/steve.png"

    Canvas {
        id: steveHeadCanvas
        anchors.fill: parent
        anchors.margins: 1
        visible: !skinCanvas.loadedOk && fallbackImg.status !== Image.Ready
        Component.onCompleted: loadImage(root.steveSkinUrl)
        onImageLoaded: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.imageSmoothingEnabled = false
            if (isImageLoaded(root.steveSkinUrl)) {
                ctx.drawImage(root.steveSkinUrl, 8, 8, 8, 8, 0, 0, width, height)
                ctx.drawImage(root.steveSkinUrl, 40, 8, 8, 8, 0, 0, width, height)
            }
        }
    }

    Image {
        id: fallbackImg
        anchors.fill: parent
        anchors.margins: 1
        visible: !skinCanvas.loadedOk && status === Image.Ready
        source: root.avatarFallbackUrl
        fillMode: Image.PreserveAspectFit
        smooth: false
        onStatusChanged: {
            if (status === Image.Error) {
                steveHeadCanvas.requestPaint()
            }
        }
    }

    Canvas {
        id: skinCanvas
        anchors.fill: parent
        anchors.margins: 1
        visible: loadedOk
        property bool loadFailed: false
        property bool loadedOk: false

        Component.onCompleted: if (root.hasDirectSkinTexture) loadImage(root.skinUrl)
        Connections {
            target: root
            function onSkinUrlChanged() {
                skinCanvas.loadFailed = false
                skinCanvas.loadedOk = false
                if (root.hasDirectSkinTexture) {
                    skinCanvas.loadImage(root.skinUrl)
                }
                skinCanvas.requestPaint()
            }
        }
        onImageLoaded: {
            if (root.hasDirectSkinTexture && isImageError(root.skinUrl)) {
                loadFailed = true
                loadedOk = false
            } else if (root.hasDirectSkinTexture && isImageLoaded(root.skinUrl)) {
                loadFailed = false
                loadedOk = true
            }
            requestPaint()
        }
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.imageSmoothingEnabled = false
            if (!root.hasDirectSkinTexture || !isImageLoaded(root.skinUrl) || isImageError(root.skinUrl)) {
                return
            }
            ctx.drawImage(root.skinUrl, 8, 8, 8, 8, 0, 0, width, height)
            ctx.drawImage(root.skinUrl, 40, 8, 8, 8, 0, 0, width, height)
        }
    }
}
