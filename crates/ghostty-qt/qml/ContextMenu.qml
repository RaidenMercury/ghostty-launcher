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
    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    z: 140
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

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

    Item {
        id: menuBoxFrame
        x: root.menuX
        y: root.menuY
        width: 240
        height: menuCol.implicitHeight + 16
        scale: root.isOpen ? 1.0 : 0.965
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

        SoftGlow {
            anchors.fill: parent
            shadowOnly: true
            radius: 14
            shadowBlur: 0.9
            shadowColor: "#e8000000"
            shadowOffsetY: 12
        }

        Rectangle {
            id: menuBox
            anchors.fill: parent
            radius: 14
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.34) : "#29ffffff"
            clip: true

            // Block misclicks on padding/dividers inside context menu from dismissing accidentally
            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.fill: parent
                radius: 14
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.theme ? root.theme.rgba(root.theme.accent, 0.14) : "#2210b981" }
                    GradientStop { position: 0.42; color: "transparent" }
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
                    var T = root.theme
                    if (root.contextKind === "group") {
                        return [
                            { id: "new_instance", label: T ? T.tr("ctx_new_instance") : "Nueva Estancia", icon: "plus", shortcut: "" },
                            { id: "rename_group", label: T ? T.tr("ctx_rename_group") : "Renombrar Grupo...", icon: "sliders", shortcut: "" },
                            { id: "delete_group", label: T ? T.tr("ctx_delete_group") : "Eliminar Grupo", icon: "trash", danger: true, shortcut: "" }
                        ]
                    }
                    if (root.contextKind === "empty") {
                        return [
                            { id: "new_instance", label: T ? T.tr("ctx_new_instance") : "Nueva Estancia", icon: "plus", shortcut: "Alt+N" },
                            { id: "import_modpack", label: T ? T.tr("ctx_import_modpack") : "Importar .mrpack / .zip", icon: "upload", shortcut: "Alt+I" },
                            { id: "divider", divider: true },
                            { id: "cycle_theme", label: T ? T.tr("ctx_cycle_theme") : "Cambiar Tema", icon: "palette", shortcut: root.theme ? root.theme.currentPreset.label : "" },
                            { id: "open_settings", label: T ? T.tr("ctx_global_settings") : "Configuración Global...", icon: "settings", shortcut: "Alt+4" }
                        ]
                    }
                    if (root.contextKind === "content") {
                        var items = []
                        if (root.updateVersion.length > 0) {
                            items.push({ id: "mod_update", label: T ? T.tr("ctx_mod_update") : "Actualizar archivo", icon: "upload", accent: true, shortcut: root.updateVersion })
                        }
                        items.push({ id: "mod_pin", label: root.isPinnedMod ? (T ? T.tr("ctx_mod_unpin") : "Desfijar versión") : (T ? T.tr("ctx_mod_pin") : "Fijar versión (Pin Lock)"), icon: "pin", shortcut: "" })
                        items.push({ id: "mod_toggle", label: root.isEnabledMod ? (T ? T.tr("ctx_mod_disable") : "Desactivar en esta estancia") : (T ? T.tr("ctx_mod_enable") : "Activar en esta estancia"), icon: "check", shortcut: "" })
                        items.push({ id: "open_folder", label: T ? T.tr("ctx_open_parent_folder") : "Abrir carpeta contenedora", icon: "folder", shortcut: "" })
                        items.push({ id: "divider", divider: true })
                        items.push({ id: "mod_delete", label: T ? T.tr("ctx_mod_delete") : "Eliminar archivo", icon: "trash", danger: true, shortcut: "" })
                        return items
                    }
                    return [
                        { id: root.isPlaying ? "stop" : "launch", label: root.isPlaying ? (T ? T.tr("ctx_stop_running") : "Detener Estancia en Juego") : ((T ? T.tr("ctx_play_prefix") : "Jugar ") + root.targetName), icon: root.isPlaying ? "square" : "play", accent: !root.isPlaying, danger: root.isPlaying, shortcut: "Enter" },
                        { id: "new_instance", label: T ? T.tr("ctx_new_instance") : "Nueva Estancia", icon: "plus", shortcut: "Alt+N" },
                        { id: "import_modpack", label: T ? T.tr("ctx_import_modpack") : "Importar Modpack (.mrpack)", icon: "upload", shortcut: "Alt+I" },
                        { id: "divider1", divider: true },
                        { id: "toggle_favorite", label: root.isFavorite ? (T ? T.tr("ctx_fav_remove") : "Quitar de Favoritos") : (T ? T.tr("ctx_fav_add") : "Añadir a Favoritos"), icon: "star", shortcut: "" },
                        { id: "assign_group", label: T ? T.tr("ctx_assign_group") : "Añadir a grupo...", icon: "folder", shortcut: "" },
                        { id: "change_icon", label: T ? T.tr("ctx_change_icon") : "Cambiar Icono...", icon: "palette", shortcut: "" },
                        { id: "duplicate", label: T ? T.tr("ctx_duplicate") : "Duplicar Estancia", icon: "copy", shortcut: "" },
                        { id: "delete_instance", label: T ? T.tr("ctx_delete_inst") : "Eliminar Estancia", icon: "trash", danger: true, shortcut: "" },
                        { id: "divider2", divider: true },
                        { id: "open_mods", label: T ? T.tr("ctx_open_mods") : "Gestor de Mods", icon: "package", shortcut: "Alt+3" },
                        { id: "open_discover", label: T ? T.tr("ctx_open_discover") : "Explorar Catálogo", icon: "compass", shortcut: "Alt+2" },
                        { id: "instance_settings", label: T ? T.tr("ctx_inst_settings") : "Ajustes de la Estancia", icon: "sliders", shortcut: "" },
                        { id: "open_folder", label: T ? T.tr("ctx_open_folder") : "Abrir Carpeta de Archivos", icon: "folder", shortcut: "" },
                        { id: "divider3", divider: true },
                        { id: "open_accounts", label: T ? T.tr("ctx_accounts_skins") : "Cuentas y Estudio de Skin...", icon: "user", shortcut: "" },
                        { id: "open_logs", label: T ? T.tr("ctx_logs_console") : "Consola de Logs JVM", icon: "terminal", shortcut: "" },
                        { id: "cycle_theme", label: T ? T.tr("ctx_cycle_theme") : "Cambiar Tema", icon: "palette", shortcut: root.theme ? root.theme.currentPreset.label : "" },
                        { id: "open_settings", label: T ? T.tr("ctx_global_settings") : "Configuración Global...", icon: "settings", shortcut: "Alt+4" }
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
                        scale: itemArea.pressed ? 0.98 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                        Behavior on color { ColorAnimation { duration: 100 } }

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
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                font.bold: !!modelData.accent
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: (modelData.shortcut || "").length > 0
                                text: modelData.shortcut || ""
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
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
}
