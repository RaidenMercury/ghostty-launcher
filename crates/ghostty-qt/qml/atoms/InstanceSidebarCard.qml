import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root
    property var theme
    property var itemData: null
    property string instId: itemData ? (itemData.id || "") : ""
    property string instName: itemData ? (itemData.name || "") : ""
    property string instLoader: itemData ? (itemData.loader || "") : ""
    property string instVersion: itemData ? (itemData.mc_version || "") : ""
    property string instIcon: itemData ? (itemData.icon || "minecraft") : "minecraft"
    property bool instFavorite: itemData ? !!itemData.favorite : false
    property int instRamMb: itemData ? (itemData.memory_max_mb || 4096) : 4096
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
    z: root.isDragging ? 100 : (fullHover.containsMouse ? 5 : 1)

    Rectangle {
        id: cardFrame
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        y: 0
        height: parent.height
        scale: root.isDragging ? 1.028 : ((cardArea.pressed || dragArea.pressed) ? 0.985 : 1.0)
        radius: 11

        // Usar Translate para que el desplazamiento visual funcione al 100% (anchors.fill bloqueaba y!)
        transform: Translate {
            id: dragShift
            y: root.visualOffsetY
            Behavior on y {
                enabled: !root.isDragging
                SpringAnimation {
                    spring: root.theme ? root.theme.springStiff : 5.6
                    damping: 0.64
                    epsilon: 0.2
                }
            }
        }

        color: root.isDragging
            ? (root.theme ? root.theme.bgElevated : "#1d222c")
            : (root.isSelected
                ? (root.theme ? root.theme.bgElevated : "#1d222c")
                : (fullHover.containsMouse ? (root.theme ? root.theme.bgCard : "#171b23") : (root.theme ? root.theme.bgSurface : "#12151b")))

        border.width: 1
        border.color: root.isDragging
            ? (root.theme ? root.theme.accent : "#10b981")
            : (root.isSelected
                ? (root.theme ? root.theme.accentBorder : "#6b10b981")
                : (fullHover.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.44) : "#5510b981") : "#0cffffff"))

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

        // Glow radial siguiendo el cursor sobre toda la tarjeta con recorte redondeado exacto
        PointerGlow {
            theme: root.theme
            enabledGlow: !root.isDragging
            cornerRadius: cardFrame.radius
            glowRadius: 120
            maxOpacity: root.isSelected ? 0.20 : 0.28
            activeOverride: fullHover.containsMouse && !root.isDragging
            manualX: fullHover.containsMouse ? fullHover.mouseX : -1
            manualY: fullHover.containsMouse ? fullHover.mouseY : -1
        }

        SoftGlow {
            visible: root.isSelected || root.isDragging
            anchors.fill: parent
            z: -1
            radius: 11
            shadowOnly: !root.isSelected
            glowColor: root.theme ? root.theme.accent : "#10b981"
            glowOpacity: root.isSelected ? 0.13 : 0.0
            blurMax: 28
            blurAmount: 0.95
            shadowColor: "#50000000"
            shadowBlur: 0.52
            shadowOffsetY: 4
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
                                        : (fullHover.containsMouse ? "#d1d5db" : "#4b5563")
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
                border.color: fullHover.containsMouse ? "#28ffffff" : "#14ffffff"
                InstanceIcon {
                    anchors.centerIn: parent
                    width: 32; height: 32
                    iconSource: root.instIcon
                }
            }

            // Título + sublínea compacta (FABRIC · 1.21.4 · 6G)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    text: root.instName
                    color: (root.isSelected || fullHover.containsMouse) ? "#f4f6f9" : "#d1d5db"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: root.instLoader.toUpperCase() + " · " + root.instVersion + " · " + Math.round(root.instRamMb / 1024) + "G"
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.features: root.theme ? root.theme.tnumFeatures : ({})
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            // Columna derecha: indicador activa arriba + estrella favorita abajo
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 6
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 11
                    Layout.preferredHeight: 11
                    Rectangle {
                        anchors.centerIn: parent
                        width: 7; height: 7; radius: 3.5
                        color: root.theme ? root.theme.accent : "#10b981"
                        visible: root.isSelected && !root.isRunning
                    }
                    Icon {
                        anchors.centerIn: parent
                        width: 11; height: 11; size: 11
                        name: "loader"
                        spinning: root.isRunning && root.visible
                        visible: root.isRunning
                        color: "#34d399"
                    }
                }
                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    Icon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        name: "star"
                        filled: root.instFavorite
                        color: root.instFavorite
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

        // Click / Doble click / Arrastrar vertical (>7px) desde cualquier parte de la tarjeta
        MouseArea {
            id: cardArea
            anchors.fill: parent
            anchors.leftMargin: 32
            anchors.rightMargin: 34
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            property real pressScopeY: 0
            property bool dragActiveOnCard: false

            onPressed: function(mouse) {
                if (mouse.button !== Qt.LeftButton) return
                var pt = mapToItem(root.dragScopeItem ? root.dragScopeItem : root.parent, mouse.x, mouse.y)
                pressScopeY = pt.y
                dragActiveOnCard = false
            }
            onPositionChanged: function(mouse) {
                if (!pressed) return
                var pt = mapToItem(root.dragScopeItem ? root.dragScopeItem : root.parent, mouse.x, mouse.y)
                if (!dragActiveOnCard && Math.abs(pt.y - pressScopeY) > 7) {
                    dragActiveOnCard = true
                    root.dragStarted(pressScopeY)
                }
                if (dragActiveOnCard) {
                    root.dragMoved(pt.y)
                }
            }
            onReleased: function(mouse) {
                if (dragActiveOnCard) {
                    dragActiveOnCard = false
                    root.dragEnded()
                    return
                }
            }
            onCanceled: {
                if (dragActiveOnCard) {
                    dragActiveOnCard = false
                    root.dragEnded()
                }
            }
            onClicked: function(mouse) {
                if (dragActiveOnCard) return
                root.selectRequested()
                if (mouse.button === Qt.RightButton) {
                    var pt = mapToItem(root.parent, mouse.x + 30, mouse.y)
                    root.contextMenuRequested(pt.x, pt.y)
                }
            }
            onDoubleClicked: if (!dragActiveOnCard) root.launchRequested()
        }

        // Sensor pasivo superior que garantiza hover/glow exacto sin robar clics ni arrastre
        MouseArea {
            id: fullHover
            anchors.fill: parent
            z: 30
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }
    }
}
