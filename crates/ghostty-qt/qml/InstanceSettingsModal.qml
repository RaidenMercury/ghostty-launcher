import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "atoms"

ModalShell {
    id: root
    property var controller
    property var instancesModel
    signal requestDelete(string instId, string instName)

    modalWidth: 670
    modalMaxHeight: 610
    title: root.instancesModel ? root.instancesModel.selected_name : "Ajustes de la Instancia"
    subtitle: root.instancesModel ? (root.instancesModel.selected_loader.toUpperCase() + " · " + root.instancesModel.selected_version + " · ID: " + root.instancesModel.selected_id) : ""
    headerIcon: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
    isInstanceIcon: true
    onCloseRequested: root.isOpen = false

    headerExtra: [
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "folder"; pixelSize: 11; text: "Directorio"
            onClicked: if (root.controller && root.instancesModel) root.controller.open_instance_folder(root.instancesModel.selected_id)
        }
    ]

    property string activeTab: "general" // "general" | "iconos" | "java" | "display"
    property string editName: ""
    property string editGroup: ""
    property string editIcon: "minecraft"
    property bool editFavorite: false
    property int editMinRam: 1024
    property int editMaxRam: 4096
    property string editJavaPath: ""
    property string editJvmArgs: ""
    property string editPreLaunch: ""
    property string editPostExit: ""
    property string editServer: ""
    property int editResW: 1920
    property int editResH: 1080
    property bool editFullscreen: false

    function loadFromSelection() {
        if (!instancesModel) return
        editName = instancesModel.selected_name
        editGroup = instancesModel.selected_group
        editIcon = instancesModel.selected_icon
        editFavorite = instancesModel.selected_favorite
        editMinRam = instancesModel.selected_min_ram_mb
        editMaxRam = instancesModel.selected_ram_mb
        editJavaPath = instancesModel.selected_java_path
        editJvmArgs = instancesModel.selected_jvm_args
        editPreLaunch = instancesModel.selected_pre_launch
        editPostExit = instancesModel.selected_post_exit
        editServer = instancesModel.selected_server
        editResW = instancesModel.selected_res_width
        editResH = instancesModel.selected_res_height
        editFullscreen = instancesModel.selected_fullscreen
    }

    onIsOpenChanged: if (isOpen) loadFromSelection()

    FileDialog {
        id: customIconDialog
        title: "Elegir icono personalizado"
        nameFilters: ["Imágenes (*.png *.jpg *.jpeg *.webp)", "Todos (*)"]
        onAccepted: if (root.controller) {
            var d = root.controller.read_local_image_data_url(selectedFile.toString())
            if (d && d.length > 0) root.editIcon = d
        }
    }

    // Tabs con subrayado --accent (exacto a 07_wk_instance_settings.png!)
    Row {
        Layout.fillWidth: true
        spacing: 22
        Repeater {
            model: [
                { id: "general", icon: "sliders", label: "General & Hooks" },
                { id: "iconos",  icon: "image",   label: "Icono" },
                { id: "java",    icon: "cpu",     label: "Java & Memoria" },
                { id: "display", icon: "monitor", label: "Pantalla & Red" }
            ]
            delegate: Item {
                id: tabItem
                required property var modelData
                width: tRow.implicitWidth + 18
                height: 36
                scale: instTabArea.pressed ? 0.97 : 1.0
                Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                readonly property bool act: root.activeTab === modelData.id
                Rectangle {
                    anchors.fill: parent; radius: 8
                    color: (!tabItem.act && instTabArea.containsMouse) ? "#10ffffff" : "transparent"
                    PointerGlow {
                        theme: root.theme; enabledGlow: !tabItem.act; cornerRadius: 8; glowRadius: 56; maxOpacity: 0.22
                        activeOverride: instTabArea.containsMouse; manualX: instTabArea.containsMouse ? instTabArea.mouseX : -1; manualY: instTabArea.containsMouse ? instTabArea.mouseY : -1
                    }
                }
                Row {
                    id: tRow; anchors.centerIn: parent; spacing: 7
                    Icon { width: 14; height: 14; name: modelData.icon; color: tabItem.act ? (root.theme ? root.theme.accent : "#10b981") : (instTabArea.containsMouse ? "#f4f6f9" : "#9ca3af"); anchors.verticalCenter: parent.verticalCenter }
                    Text { text: modelData.label; color: tabItem.act ? (root.theme ? root.theme.accent : "#10b981") : (instTabArea.containsMouse ? "#f4f6f9" : "#9ca3af"); font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                }
                Rectangle {
                    visible: parent.act
                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                    height: 2; radius: 1; color: root.theme ? root.theme.accent : "#10b981"
                }
                MouseArea { id: instTabArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activeTab = modelData.id }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(350, contentHeight)
        contentWidth: width
        contentHeight: tabBody.implicitHeight
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: tabBody; width: parent.width; spacing: 14

            // TAB GENERAL
            ColumnLayout {
                visible: root.activeTab === "general"; Layout.fillWidth: true; spacing: 12
                Text { text: "Nombre de la Estancia"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; text: root.editName; onEdited: function(v) { root.editName = v } }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }
                Text { text: "Comando Pre-Lanzamiento"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: "ej. gamemoderun"; text: root.editPreLaunch; onEdited: function(v) { root.editPreLaunch = v } }
                Text { text: "Comando Post-Salida"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: "ej. backup-world.sh"; text: root.editPostExit; onEdited: function(v) { root.editPostExit = v } }
                Row {
                    spacing: 12
                    PillFilter { theme: root.theme; label: root.editFavorite ? "★ Favorito" : "☆ Marcar favorito"; active: root.editFavorite; onClicked: root.editFavorite = !root.editFavorite }
                    GlassInput { width: 180; boxHeight: 30; theme: root.theme; placeholderText: "Grupo (opcional)"; text: root.editGroup; onEdited: function(v) { root.editGroup = v } }
                }
            }

            // TAB ICONO
            ColumnLayout {
                visible: root.activeTab === "iconos"; Layout.fillWidth: true; spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: "Iconos Oficiales o Personalizado"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12 }
                    GhostButton { theme: root.theme; buttonHeight: 30; iconName: "upload"; text: "Subir PNG/JPG"; onClicked: customIconDialog.open() }
                }
                GridLayout {
                    Layout.fillWidth: true; columns: 8; columnSpacing: 8; rowSpacing: 8
                    Repeater {
                        model: ["minecraft", "ghostty", "/icons/minecraft/diamond_sword.png", "/icons/minecraft/diamond_pickaxe.png", "/icons/minecraft/emerald.png", "/icons/minecraft/diamond.png", "/icons/minecraft/ender_pearl.png", "/icons/minecraft/nether_star.png", "/icons/minecraft/crafting_table_front.png", "/icons/minecraft/furnace_front.png", "/icons/minecraft/tnt_side.png", "/icons/minecraft/enchanted_book.png", "/icons/minecraft/totem_of_undying.png", "/icons/minecraft/golden_apple.png", "/icons/minecraft/netherite_ingot.png", "/icons/minecraft/trident.png"]
                        delegate: Rectangle {
                            id: iconTile
                            required property string modelData
                            width: 52; height: 52; radius: 10
                            readonly property bool sel: root.editIcon === modelData
                            color: sel ? (root.theme ? root.theme.accentSoft : "#2210b981") : (iconArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                            border.width: sel ? 1.5 : 1
                            border.color: sel ? (root.theme ? root.theme.accent : "#10b981") : (iconArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#44ffffff") : "#12ffffff")
                            scale: iconArea.pressed ? 0.95 : 1.0
                            Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                            PointerGlow {
                                theme: root.theme; enabledGlow: !iconTile.sel; cornerRadius: 10; glowRadius: 48; maxOpacity: 0.24
                                activeOverride: iconArea.containsMouse; manualX: iconArea.containsMouse ? iconArea.mouseX : -1; manualY: iconArea.containsMouse ? iconArea.mouseY : -1
                            }
                            InstanceIcon { anchors.centerIn: parent; width: 32; height: 32; iconSource: modelData }
                            MouseArea { id: iconArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.editIcon = modelData }
                        }
                    }
                }
            }

            // TAB JAVA & MEMORIA
            ColumnLayout {
                visible: root.activeTab === "java"; Layout.fillWidth: true; spacing: 12
                Text { text: "Ruta Ejecutable Java"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: "Autodetectado"; text: root.editJavaPath; onEdited: function(v) { root.editJavaPath = v } }
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Memoria Mínima (-Xms MB)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                            Text { text: (root.editMinRam / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.Bold }
                        }
                        GlassInput {
                            Layout.fillWidth: true; theme: root.theme; boxHeight: 36; monospace: true; placeholderText: "1024"
                            text: "" + root.editMinRam
                            onEdited: function(v) {
                                var n = parseInt(v.replace(/[^0-9]/g, ""), 10)
                                if (!isNaN(n) && n >= 256) root.editMinRam = Math.min(65536, n)
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Memoria Máxima (-Xmx MB)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                            Text { text: (root.editMaxRam / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.Bold }
                        }
                        GlassInput {
                            Layout.fillWidth: true; theme: root.theme; boxHeight: 36; monospace: true; placeholderText: "4096"
                            text: "" + root.editMaxRam
                            onEdited: function(v) {
                                var n = parseInt(v.replace(/[^0-9]/g, ""), 10)
                                if (!isNaN(n) && n >= 512) root.editMaxRam = Math.min(65536, n)
                            }
                        }
                    }
                }
                Text { text: "Argumentos JVM"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; text: root.editJvmArgs; onEdited: function(v) { root.editJvmArgs = v } }
            }

            // TAB PANTALLA & RED
            ColumnLayout {
                visible: root.activeTab === "display"; Layout.fillWidth: true; spacing: 12
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        Text { text: "Ancho (px)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        GlassInput { Layout.fillWidth: true; theme: root.theme; text: "" + root.editResW; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n)) root.editResW = n } }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        Text { text: "Alto (px)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        GlassInput { Layout.fillWidth: true; theme: root.theme; text: "" + root.editResH; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n)) root.editResH = n } }
                    }
                }
                PillFilter { theme: root.theme; label: "Pantalla Completa (--fullscreen)"; active: root.editFullscreen; onClicked: root.editFullscreen = !root.editFullscreen }
                Text { text: "Servidor Auto-Conectar"; color: "#9ca3af"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: "ej. mc.servidor.com"; text: root.editServer; onEdited: function(v) { root.editServer = v } }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    RowLayout {
        Layout.fillWidth: true; spacing: 8
        GhostButton { theme: root.theme; buttonHeight: 36; iconName: "copy"; text: "Duplicar"; onClicked: if (root.controller && root.instancesModel) { root.controller.duplicate_instance_by_id(root.instancesModel.selected_id); root.isOpen = false } }
        GhostButton { theme: root.theme; variant: "danger"; buttonHeight: 36; iconName: "trash"; text: "Eliminar"; onClicked: if (root.instancesModel) { root.isOpen = false; root.requestDelete(root.instancesModel.selected_id, root.instancesModel.selected_name) } }
        Item { Layout.fillWidth: true }
        GhostButton { theme: root.theme; buttonHeight: 36; text: "Cancelar"; onClicked: root.isOpen = false }
        GhostButton {
            theme: root.theme; variant: "primary"; buttonHeight: 36; iconName: "save"; horizontalPadding: 16; text: "Guardar Ajustes"
            onClicked: {
                if (root.controller && root.instancesModel) {
                    root.controller.update_instance_fields(root.instancesModel.selected_id, root.editName, root.editGroup, root.editIcon, root.editFavorite, root.editMinRam, root.editMaxRam, root.editJavaPath, root.editJvmArgs, root.editPreLaunch, root.editPostExit, root.editServer, root.editResW, root.editResH, root.editFullscreen)
                }
                root.isOpen = false
            }
        }
    }
}
