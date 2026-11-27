import QtQuick
import QtQuick.Layouts
import ".."
import "../atoms"

Rectangle {
    id: root
    property var theme
    property var controller
    property string activeSection: "general"
    signal sectionSelected(string sectionId)

    Layout.preferredWidth: 215
    Layout.fillHeight: true
    color: root.theme ? root.theme.bgVoid : "#0c0e12"

    Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 5

        Repeater {
            model: [
                { id: "general",    icon: "sliders",  key: "sec_general",    fallback: "General" },
                { id: "java",       icon: "cpu",      key: "sec_java",       fallback: "Java Runtime" },
                { id: "memory",     icon: "hard-drive", key: "sec_memory",   fallback: "Memoria & JVM" },
                { id: "discord",    icon: "activity", key: "sec_discord",    fallback: "Discord RPC" },
                { id: "appearance", icon: "palette",  key: "sec_appearance", fallback: "Apariencia" },
                { id: "advanced",   icon: "terminal", key: "sec_advanced",   fallback: "Avanzado" }
            ]
            delegate: Rectangle {
                id: secCard
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 10
                readonly property bool active: root.activeSection === modelData.id
                color: active
                    ? (root.theme ? root.theme.accentSoft : "#2210b981")
                    : (secArea.containsMouse ? "#12ffffff" : "transparent")
                border.width: active ? 1 : (secArea.containsMouse ? 1 : 0)
                border.color: active
                    ? (root.theme ? root.theme.accentBorder : "#5510b981")
                    : (root.theme ? root.theme.rgba(root.theme.accent, 0.32) : "#3310b981")

                scale: secArea.pressed ? 0.975 : 1.0
                Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                Rectangle {
                    visible: secCard.active
                    width: 3; height: 18; radius: 1.5
                    anchors.left: parent.left; anchors.leftMargin: 3; anchors.verticalCenter: parent.verticalCenter
                    color: root.theme ? root.theme.accent : "#10b981"
                }

                PointerGlow {
                    theme: root.theme; enabledGlow: !secCard.active; cornerRadius: 10; glowRadius: 84; maxOpacity: 0.22
                    activeOverride: secArea.containsMouse; manualX: secArea.containsMouse ? secArea.mouseX : -1; manualY: secArea.containsMouse ? secArea.mouseY : -1
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 12
                    spacing: 10
                    Icon {
                        Layout.preferredWidth: 15; Layout.preferredHeight: 15
                        name: modelData.icon
                        color: secCard.active ? (root.theme ? root.theme.accentHover : "#6ee7b7") : "#9ca3af"
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.theme ? root.theme.tr(modelData.key) : modelData.fallback
                        color: secCard.active ? "#f4f6f9" : "#d1d5db"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                        font.weight: secCard.active ? Font.DemiBold : Font.Medium
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: secArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.sectionSelected(modelData.id)
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Carpeta Raíz exactamente abajo a la izquierda (matching 04_wk_settings_general.png!)
        GhostButton {
            theme: root.theme
            fillWidth: true
            buttonHeight: 36
            cornerRadius: 10
            iconName: "folder"
            pixelSize: 12
            text: root.theme ? root.theme.tr("root_folder") : "Carpeta Raíz"
            onClicked: if (root.controller) root.controller.open_launcher_folder()
        }
    }
}
