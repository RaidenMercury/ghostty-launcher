import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property bool isOpen: false
    property real menuX: 0
    property real menuY: 0
    property string contextKind: "instance" // "instance" | "group" | "empty" | "content"
    property string targetName: ""
    property string targetMeta: ""
    property bool isFavorite: false
    property bool isPlaying: false
    property bool isEnabledMod: true
    property bool isPinnedMod: false
    property string updateVersion: ""

    signal actionTriggered(string actionId)

    anchors.fill: parent
    visible: isOpen
    z: 140

    function openAt(mx, my, kind, name, meta, fav, playing) {
        contextKind = kind || "instance"
        targetName = name || "GhosttyLauncher"
        targetMeta = meta || ""
        isFavorite = !!fav
        isPlaying = !!playing
        menuX = Math.max(12, Math.min(mx, width - 252))
        menuY = Math.max(12, Math.min(my, height - 420))
        isOpen = true
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.isOpen = false
    }

    Rectangle {
        id: menuBox
        x: root.menuX
        y: root.menuY
        width: 240
        height: menuCol.implicitHeight + 16
        radius: 14
        color: root.theme ? root.theme.bgSurface : "#14171e"
        border.width: 1
        border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.36) : "#29ffffff"

        Rectangle {
            anchors.fill: parent
            radius: 14
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.theme ? root.theme.rgba(root.theme.accent, 0.16) : "#2210b981" }
                GradientStop { position: 0.45; color: "transparent" }
            }
        }

        Column {
            id: menuCol
            anchors.fill: parent
            anchors.margins: 8
            spacing: 2

            // Header
            RowLayout {
                width: parent.width - 12
                x: 6
                Text {
                    Layout.fillWidth: true
                    text: root.targetName
                    color: "#e5e7eb"
                    font.pixelSize: 10
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    visible: root.targetMeta.length > 0
                    text: root.targetMeta
                    color: "#9ca3af"
                    font.pixelSize: 9
                }
            }

            Rectangle { width: parent.width; height: 1; color: "#1affffff" }

            Repeater {
                model: {
                    if (root.contextKind === "group") {
                        return [
                            { id: "new_instance", label: "Nueva Estancia", icon: "plus", shortcut: "" },
                            { id: "rename_group", label: "Renombrar Grupo...", icon: "sliders", shortcut: "" },
                            { id: "delete_group", label: "Eliminar Grupo", icon: "trash", danger: true, shortcut: "" }
                        ]
                    }
                    if (root.contextKind === "empty") {
                        return [
                            { id: "new_instance", label: "Nueva Estancia", icon: "plus", shortcut: "Alt+N" },
                            { id: "import_modpack", label: "Importar .mrpack / .zip", icon: "upload", shortcut: "Alt+I" },
                            { id: "divider", divider: true },
                            { id: "cycle_theme", label: "Cambiar Tema", icon: "palette", shortcut: root.theme ? root.theme.currentPreset.label : "" },
                            { id: "open_settings", label: "Configuración Global...", icon: "settings", shortcut: "Alt+4" }
                        ]
                    }
                    if (root.contextKind === "content") {
                        var items = []
                        if (root.updateVersion.length > 0) {
                            items.push({ id: "mod_update", label: "Actualizar archivo", icon: "upload", accent: true, shortcut: root.updateVersion })
                        }
                        items.push({ id: "mod_pin", label: root.isPinnedMod ? "Desfijar versión" : "Fijar versión (Pin Lock)", icon: "pin", shortcut: "" })
                        items.push({ id: "mod_toggle", label: root.isEnabledMod ? "Desactivar en esta estancia" : "Activar en esta estancia", icon: "check", shortcut: "" })
                        items.push({ id: "open_folder", label: "Abrir carpeta contenedora", icon: "folder", shortcut: "" })
                        items.push({ id: "divider", divider: true })
                        items.push({ id: "mod_delete", label: "Eliminar archivo", icon: "trash", danger: true, shortcut: "" })
                        return items
                    }
                    return [
                        { id: root.isPlaying ? "stop" : "launch", label: root.isPlaying ? "Detener Estancia en Juego" : ("Jugar " + root.targetName), icon: root.isPlaying ? "square" : "play", accent: !root.isPlaying, danger: root.isPlaying, shortcut: "Enter" },
                        { id: "new_instance", label: "Nueva Estancia", icon: "plus", shortcut: "Alt+N" },
                        { id: "import_modpack", label: "Importar Modpack (.mrpack)", icon: "upload", shortcut: "Alt+I" },
                        { id: "divider1", divider: true },
                        { id: "toggle_favorite", label: root.isFavorite ? "Quitar de Favoritos" : "Añadir a Favoritos", icon: "star", shortcut: "" },
                        { id: "assign_group", label: "Añadir a grupo...", icon: "folder", shortcut: "" },
                        { id: "change_icon", label: "Cambiar Icono...", icon: "palette", shortcut: "" },
                        { id: "duplicate", label: "Duplicar Estancia", icon: "copy", shortcut: "" },
                        { id: "delete_instance", label: "Eliminar Estancia", icon: "trash", danger: true, shortcut: "" },
                        { id: "divider2", divider: true },
                        { id: "open_mods", label: "Gestor de Mods", icon: "package", shortcut: "Alt+3" },
                        { id: "open_discover", label: "Explorar Modrinth", icon: "compass", shortcut: "Alt+2" },
                        { id: "instance_settings", label: "Ajustes de la Estancia", icon: "sliders", shortcut: "" },
                        { id: "open_folder", label: "Abrir Carpeta de Archivos", icon: "folder", shortcut: "" },
                        { id: "divider3", divider: true },
                        { id: "open_accounts", label: "Cuentas y Estudio de Skin...", icon: "user", shortcut: "" },
                        { id: "open_logs", label: "Consola de Logs JVM", icon: "terminal", shortcut: "" },
                        { id: "cycle_theme", label: "Cambiar Tema", icon: "palette", shortcut: root.theme ? root.theme.currentPreset.label : "" },
                        { id: "open_settings", label: "Configuración Global...", icon: "settings", shortcut: "Alt+4" }
                    ]
                }

                delegate: Item {
                    width: menuCol.width
                    height: modelData.divider ? 7 : 28

                    Rectangle {
                        visible: !!modelData.divider
                        width: parent.width
                        height: 1
                        anchors.verticalCenter: parent.verticalCenter
                        color: "#1affffff"
                    }

                    Rectangle {
                        visible: !modelData.divider
                        anchors.fill: parent
                        radius: 8
                        color: itemArea.containsMouse
                            ? (modelData.danger ? "#26ef4444" : (root.theme ? root.theme.rgba(root.theme.accent, 0.18) : "#2210b981"))
                            : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Icon {
                                width: 13
                                height: 13
                                name: modelData.icon || "box"
                                filled: modelData.icon === "play" || modelData.icon === "square"
                                color: modelData.danger ? "#f87171" :
                                       (modelData.accent ? (root.theme ? root.theme.accent : "#10b981") : "#d1d5db")
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.label || ""
                                color: modelData.danger ? "#fca5a5" : "#f3f4f6"
                                font.pixelSize: 11
                                font.bold: !!modelData.accent
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: (modelData.shortcut || "").length > 0
                                text: modelData.shortcut || ""
                                color: "#9ca3af"
                                font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                font.pixelSize: 9
                            }
                        }

                        MouseArea {
                            id: itemArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.isOpen = false
                                root.actionTriggered(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
