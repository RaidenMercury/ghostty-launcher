import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller
    property var instancesModel
    signal requestDelete(string instId, string instName)
    signal requestIconPicker()

    modalWidth: 700
    modalMaxHeight: 556
    modalHeight: Math.min(root.height > 80 ? (root.height - 52) : 550, 550)
    title: root.instancesModel ? root.instancesModel.selected_name : (root.theme ? root.theme.tr("inst_set_default_title") : "")
    subtitle: root.instancesModel ? (root.instancesModel.selected_loader.toUpperCase() + " · " + root.instancesModel.selected_version + " · ID: " + root.instancesModel.selected_id) : ""
    headerIcon: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
    isInstanceIcon: true
    onCloseRequested: root.isOpen = false

    headerExtra: [
        GhostButton {
            theme: root.theme; buttonHeight: 30; cornerRadius: 8; iconName: "folder"; pixelSize: 11; text: root.theme ? root.theme.tr("inst_set_folder_btn") : ""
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

    // Tabs con subrayado --accent (responsivo y contenido dentro de la ventana fija)
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: [
                { id: "general", icon: "sliders", key: "inst_tab_general" },
                { id: "iconos",  icon: "image",   key: "inst_tab_icons" },
                { id: "java",    icon: "cpu",     key: "inst_tab_java" },
                { id: "display", icon: "monitor", key: "inst_tab_display" }
            ]
            delegate: Item {
                id: tabItem
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: 36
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
                RowLayout {
                    id: tRow
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6
                    Item { Layout.fillWidth: true }
                    Icon { Layout.preferredWidth: 14; Layout.preferredHeight: 14; size: 14; name: modelData.icon; color: tabItem.act ? (root.theme ? root.theme.accent : "#10b981") : (instTabArea.containsMouse ? "#f4f6f9" : "#9ca3af") }
                    Text { Layout.maximumWidth: Math.max(40, tabItem.width - 34); elide: Text.ElideRight; text: root.theme ? root.theme.tr(modelData.key) : ""; color: tabItem.act ? (root.theme ? root.theme.accent : "#10b981") : (instTabArea.containsMouse ? "#f4f6f9" : "#9ca3af"); font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                }
                Rectangle {
                    visible: tabItem.act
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
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: tabBody.implicitHeight
        clip: true
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: tabBody; width: parent.width; spacing: 14

            // TAB GENERAL
            ColumnLayout {
                visible: root.activeTab === "general"; Layout.fillWidth: true; spacing: 12
                Text { text: root.theme ? root.theme.tr("inst_name_label") : "Nombre de la Estancia"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; text: root.editName; onEdited: function(v) { root.editName = v } }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }
                Text { text: root.theme ? root.theme.tr("pre_launch_label") : "Comando Pre-Lanzamiento"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: root.theme ? root.theme.tr("pre_launch_ph") : "ej. gamemoderun"; text: root.editPreLaunch; onEdited: function(v) { root.editPreLaunch = v } }
                Text { text: root.theme ? root.theme.tr("post_exit_label") : "Comando Post-Salida"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: root.theme ? root.theme.tr("post_exit_ph") : "ej. backup-world.sh"; text: root.editPostExit; onEdited: function(v) { root.editPostExit = v } }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    PillFilter { theme: root.theme; label: root.editFavorite ? (root.theme ? root.theme.tr("inst_fav_active") : "★ Favorito") : (root.theme ? root.theme.tr("inst_fav_inactive") : "☆ Marcar favorito"); active: root.editFavorite; onClicked: root.editFavorite = !root.editFavorite }
                    GlassInput { Layout.fillWidth: true; Layout.maximumWidth: 220; boxHeight: 30; theme: root.theme; placeholderText: root.theme ? root.theme.tr("inst_group_label") : "Grupo"; text: root.editGroup; onEdited: function(v) { root.editGroup = v } }
                    Item { Layout.fillWidth: true }
                }
            }

            // TAB ICONO
            ColumnLayout {
                visible: root.activeTab === "iconos"; Layout.fillWidth: true; spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("inst_official_icons") : "Iconos Oficiales o Personalizado"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12 }
                    GhostButton { theme: root.theme; variant: "accent_subtle"; buttonHeight: 32; iconName: "upload"; text: root.theme ? root.theme.tr("inst_upload_png") : "Subir PNG/JPG"; onClicked: root.requestIconPicker() }
                }
                GridLayout {
                    Layout.fillWidth: true; columns: 8; columnSpacing: 10; rowSpacing: 10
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
                visible: root.activeTab === "java"; Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 12
                Text { text: root.theme ? root.theme.tr("inst_java_path") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: root.theme ? root.theme.tr("inst_java_ph") : ""; text: root.editJavaPath; onEdited: function(v) { root.editJavaPath = v } }
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1; spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight; text: root.theme ? root.theme.tr("ram_min_mb") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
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
                        Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1; spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight; text: root.theme ? root.theme.tr("ram_max_mb") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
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
                Text { text: root.theme ? root.theme.tr("jvm_args") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; text: root.editJvmArgs; onEdited: function(v) { root.editJvmArgs = v } }
            }

            // TAB PANTALLA & RED
            ColumnLayout {
                visible: root.activeTab === "display"; Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 14
                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1; spacing: 5
                        Text { text: root.theme ? root.theme.tr("width_px") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        GlassInput { Layout.fillWidth: true; theme: root.theme; text: "" + root.editResW; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n)) root.editResW = n } }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 1; spacing: 5
                        Text { text: root.theme ? root.theme.tr("height_px") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        GlassInput { Layout.fillWidth: true; theme: root.theme; text: "" + root.editResH; onEdited: function(v) { var n = parseInt(v); if (!isNaN(n)) root.editResH = n } }
                    }
                }
                PillFilter { theme: root.theme; label: root.theme ? root.theme.tr("fullscreen_flag") : ""; active: root.editFullscreen; onClicked: root.editFullscreen = !root.editFullscreen }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 5
                    Text { text: root.theme ? root.theme.tr("gen_autoconnect_opt") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: root.theme ? root.theme.tr("gen_autoconnect_ph") : ""; text: root.editServer; onEdited: function(v) { root.editServer = v } }
                }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    RowLayout {
        Layout.fillWidth: true; spacing: 8
        GhostButton { theme: root.theme; buttonHeight: 36; iconName: "copy"; text: root.theme ? root.theme.tr("duplicate_label") : ""; onClicked: if (root.controller && root.instancesModel) { root.controller.duplicate_instance_by_id(root.instancesModel.selected_id); root.isOpen = false } }
        GhostButton { theme: root.theme; variant: "danger"; buttonHeight: 36; iconName: "trash"; text: root.theme ? root.theme.tr("delete_label") : ""; onClicked: if (root.instancesModel) { root.isOpen = false; root.requestDelete(root.instancesModel.selected_id, root.instancesModel.selected_name) } }
        Item { Layout.fillWidth: true }
        GhostButton { theme: root.theme; buttonHeight: 36; text: root.theme ? root.theme.tr("cancel") : ""; onClicked: root.isOpen = false }
        GhostButton {
            theme: root.theme; variant: "primary"; buttonHeight: 36; iconName: "save"; horizontalPadding: 16; text: root.theme ? root.theme.tr("inst_save_settings") : ""
            onClicked: {
                if (root.controller && root.instancesModel) {
                    root.controller.update_instance_fields(root.instancesModel.selected_id, root.editName, root.editGroup, root.editIcon, root.editFavorite, root.editMinRam, root.editMaxRam, root.editJavaPath, root.editJvmArgs, root.editPreLaunch, root.editPostExit, root.editServer, root.editResW, root.editResH, root.editFullscreen)
                }
                root.isOpen = false
            }
        }
    }
}
