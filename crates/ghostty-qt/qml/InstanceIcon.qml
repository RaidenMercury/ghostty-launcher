import QtQuick

Item {
    id: root
    property string iconSource: "minecraft"
    width: 44
    height: 44

    readonly property bool isPixelIcon: iconSource.indexOf("/icons/minecraft/") >= 0

    readonly property string resolvedUrl: {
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

    Image {
        id: img
        anchors.fill: parent
        source: root.resolvedUrl
        fillMode: Image.PreserveAspectFit
        smooth: !root.isPixelIcon
        mipmap: !root.isPixelIcon
        onStatusChanged: {
            if (status === Image.Error && source != "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png") {
                source = "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png"
            }
        }
    }
}
