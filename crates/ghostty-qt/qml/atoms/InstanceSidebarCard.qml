import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root
    property var theme
    property var itemData
    property Item dragScopeItem: null
    property bool isSelected: false
    property bool isRunning: false
    property bool isDragging: false
    property real visualOffsetY: 0

    signal selectRequested()
    signal launchRequested()
    signal toggleFavoriteRequested()
    signal contextMenuRequested(real mx, real my)
    signal dragStarted(real globalY)
    signal dragMoved(real globalY)
    signal dragEnded()

    implicitHeight: 68
    z: root.isDragging ? 100 : (cardHover.hovered ? 5 : 1)

    HoverHandler {
        id: cardHover
        acceptedDevices: PointerDevice.Mouse | PointerDevice.Stylus
    }

    Rectangle {
        id: cardFrame
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        y: root.visualOffsetY
        scale: root.isDragging ? 1.02 : (cardArea.pressed ? 0.985 : 1.0)
        radius: 11

        color: root.isDragging
            ? (root.theme ? root.theme.bgElevated : "#1d222c")
            : (root.isSelected
                ? (root.theme ? root.theme.bgElevated : "#1d222c")
                : (cardHover.hovered ? (root.theme ? root.theme.bgCard : "#171b23") : (root.theme ? root.theme.bgSurface : "#12151b")))

        border.width: 1
        border.color: root.isDragging
            ? (root.theme ? root.theme.accentBorder : "#6610b981")
            : (root.isSelected
                ? (root.theme ? root.theme.accentBorder : "#6b10b981")
                : (cardHover.hovered ? (root.theme ? root.theme.rgba(root.theme.accent, 0.38) : "#4410b981") : "#0cffffff"))

        Behavior on y {
            enabled: !root.isDragging
            SpringAnimation {
                spring: root.theme ? root.theme.springStiff : 5.4
                damping: 0.64
                epsilon: 0.25
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.theme ? root.theme.durPress : 110
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
            }
        }
        Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
        Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

        // Tinte acento 14% en tarjeta seleccionada (exacto .instance-card.active)
        Rectangle {
            visible: root.isSelected && !root.isDragging
            anchors.fill: parent
            radius: parent.radius
            color: root.theme ? root.theme.accentSoft : "#2410b981"
        }

        // Glow radial siguiendo al cursor dentro de la tarjeta según el color del launcher
        PointerGlow {
            theme: root.theme
            enabledGlow: !root.isDragging
            glowRadius: 110
            maxOpacity: root.isSelected ? 0.16 : 0.22
            activeOverride: cardHover.hovered
            manualX: cardHover.hovered ? cardHover.point.position.x : -1
            manualY: cardHover.hovered ? cardHover.point.position.y : -1
        }

        SoftGlow {
            visible: root.isDragging
            anchors.fill: parent; z: -1; radius: 11; shadowOnly: true; shadowColor: "#cc000000"; shadowBlur: 0.78; shadowOffsetY: 8
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 10
            spacing: 9

            // Grip vertical claro y responsivo para reordenar
            Item {
                Layout.preferredWidth: 26
                Layout.fillHeight: true
                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: 2
                        Column {
                            spacing: 3
                            Repeater {
                                model: 3
                                Rectangle {
                                    width: 2.5; height: 2.5; radius: 1.25
                                    color: (dragArea.containsMouse || root.isDragging)
                                        ? (root.theme ? root.theme.accent : "#10b981")
                                        : (cardHover.hovered ? "#9ca3af" : "#4b5563")
                                }
                            }
                        }
                    }
                }
                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    preventStealing: true
                    onPressed: function(mouse) {
                        var pt = mapToItem(root.dragScopeItem ? root.dragScopeItem : root.parent, mouse.x, mouse.y)
                        root.dragStarted(pt.y)
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var pt = mapToItem(root.dragScopeItem ? root.dragScopeItem : root.parent, mouse.x, mouse.y)
                        root.dragMoved(pt.y)
                    }
                    onReleased: root.dragEnded()
                    onCanceled: root.dragEnded()
                }
            }

            // Icono 42x42 dentro de control glass sutil
            Rectangle {
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                radius: 9
                color: root.theme ? root.theme.bgCard : "#171b23"
                border.width: 1
                border.color: "#14ffffff"
                InstanceIcon {
                    anchors.centerIn: parent
                    width: 32; height: 32
                    iconSource: root.itemData ? (root.itemData.icon || "minecraft") : "minecraft"
                }
            }

            // Título + sublínea compacta (FABRIC · 1.21.4 · 6G)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    text: root.itemData ? (root.itemData.name || "") : ""
                    color: (root.isSelected || cardArea.containsMouse) ? "#f4f6f9" : "#d1d5db"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: root.itemData
                        ? ((root.itemData.loader || "").toUpperCase() + " · " + (root.itemData.mc_version || "") + " · " + Math.round((root.itemData.memory_max_mb || 4096) / 1024) + "G")
                        : ""
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.features: root.theme ? root.theme.tnumFeatures : ({})
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            // Columna derecha: indicador activa arriba + estrella favorita abajo (exacto a 01_wk_instances.png)
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 6
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 3.5
                    color: root.isRunning ? "#34d399" : (root.theme ? root.theme.accent : "#10b981")
                    opacity: (root.isSelected || root.isRunning) ? 1.0 : 0.0
                }
                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    Icon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        name: "star"
                        filled: root.itemData && !!root.itemData.favorite
                        color: (root.itemData && root.itemData.favorite)
                            ? "#f43f5e"
                            : (favArea.containsMouse ? "#e2e7ef" : "#6b7280")
                    }
                    MouseArea {
                        id: favArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleFavoriteRequested()
                    }
                }
            }
        }

        MouseArea {
            id: cardArea
            anchors.fill: parent
            anchors.leftMargin: 32
            anchors.rightMargin: 34
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                root.selectRequested()
                if (mouse.button === Qt.RightButton) {
                    var pt = mapToItem(root.parent, mouse.x + 30, mouse.y)
                    root.contextMenuRequested(pt.x, pt.y)
                }
            }
            onDoubleClicked: root.launchRequested()
        }
    }
}
