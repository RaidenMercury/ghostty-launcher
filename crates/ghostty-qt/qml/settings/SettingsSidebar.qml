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
                    ? (root.theme ? root.theme.accent : "#10b981")
                    : (secArea.containsMouse ? "#0dffffff" : "transparent")

                Behavior on color { ColorAnimation { duration: 130 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    spacing: 10
                    Icon {
                        Layout.preferredWidth: 15; Layout.preferredHeight: 15
                        name: modelData.icon
                        color: secCard.active ? (root.theme ? root.theme.accentFg : "#ffffff") : "#9ca3af"
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.theme ? root.theme.tr(modelData.key) : modelData.fallback
                        color: secCard.active ? (root.theme ? root.theme.accentFg : "#ffffff") : "#d1d5db"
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
