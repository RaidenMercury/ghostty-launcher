import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Item {
    id: root
    property var theme
    property var controller
    property var instancesModel
    property bool isOpen: false
    property string activeTab: "general" // "general" | "iconos" | "java" | "display"

    signal requestDelete(string instanceId, string instanceName)

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    z: 120
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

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
    property int editResW: 854
    property int editResH: 480
    property bool editFullscreen: false

    readonly property var presetIcons: [
        "minecraft", "ghostty",
        "/icons/minecraft/diamond_sword.png",
        "/icons/minecraft/diamond_pickaxe.png",
        "/icons/minecraft/diamond_axe.png",
        "/icons/minecraft/diamond.png",
        "/icons/minecraft/netherite_sword.png",
        "/icons/minecraft/golden_apple.png",
        "/icons/minecraft/totem_of_undying.png",
        "/icons/minecraft/ender_pearl.png",
        "/icons/minecraft/enchanted_book.png",
        "/icons/minecraft/bow.png",
        "/icons/minecraft/trident.png",
        "/icons/minecraft/redstone.png",
        "/icons/minecraft/emerald.png",
        "/icons/minecraft/amethyst_shard.png",
        "/icons/minecraft/nether_star.png",
        "/icons/minecraft/heart_of_the_sea.png",
        "/icons/minecraft/elytra.png",
        "/icons/minecraft/potion.png",
        "/icons/minecraft/tnt_side.png",
        "/icons/minecraft/crafting_table_front.png",
        "/icons/minecraft/furnace_front.png",
        "/icons/minecraft/bookshelf.png"
    ]

    function loadFromSelected() {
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

    onVisibleChanged: if (visible) loadFromSelected()

    FileDialog {
        id: customIconDialog
        title: "Seleccionar icono personalizado (.png)"
        nameFilters: ["Imagen PNG (*.png)"]
        onAccepted: {
            if (root.controller) {
                var dataUrl = root.controller.read_local_image_data_url(selectedFile.toString())
                if (dataUrl.length > 0) root.editIcon = dataUrl
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#b806080c"
        MouseArea { anchors.fill: parent; onClicked: root.isOpen = false }
    }

    Item {
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 700)
        height: Math.min(parent.height - 36, 540)
        scale: root.isOpen ? 1.0 : 0.965
        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

        SoftGlow {
            anchors.fill: parent
            shadowOnly: true
            radius: 20
            shadowBlur: 0.9
            shadowColor: "#e6000000"
            shadowOffsetY: 14
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#29ffffff"
            clip: true

            // Swallow empty-space clicks inside modal so misclicks never dismiss
            MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                InstanceIcon { width: 38; height: 38; iconSource: root.editIcon }
                Column {
                    Layout.fillWidth: true
                    Text {
                        text: (root.theme ? root.theme.tr("inst_set_header") : "AJUSTES DE ESTANCIA") + " · " + root.editName
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 18
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        text: root.instancesModel ? (root.instancesModel.selected_loader.toUpperCase() + " · " + root.instancesModel.selected_version) : ""
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                    }
                }
                MouseArea {
                    width: 30; height: 30
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.isOpen = false
                    Icon { anchors.centerIn: parent; width: 14; height: 14; name: "x"; color: "#9ca3af" }
                }
            }

            // Tabs
            Row {
                spacing: 6
                Repeater {
                    model: [
                        { id: "general", key: "inst_tab_general" },
                        { id: "iconos", key: "inst_tab_icons" },
                        { id: "java", key: "inst_tab_java" },
                        { id: "display", key: "inst_tab_display" }
                    ]
                    delegate: Rectangle {
                        height: 32
                        width: tTxt.implicitWidth + 24
                        radius: 8
                        readonly property bool active: root.activeTab === modelData.id
                        color: active ? (root.theme ? root.theme.accent : "#10b981") : "#0bffffff"
                        border.width: 1
                        border.color: active ? "transparent" : "#1fffffff"
                        Text {
                            id: tTxt
                            anchors.centerIn: parent
                            text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                            color: "#ffffff"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            font.bold: active
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.activeTab = modelData.id }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: "#1affffff" }

            // Tab Contents
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // TAB 1: GENERAL
                ColumnLayout {
                    visible: root.activeTab === "general"
                    anchors.fill: parent
                    spacing: 12

                    Text { text: root.theme ? root.theme.tr("inst_name_label") : "Nombre de la estancia"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    TextField {
                        Layout.fillWidth: true
                        text: root.editName
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                        onTextChanged: root.editName = text
                        background: Rectangle { height: 38; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                    }

                    Text { text: root.theme ? root.theme.tr("inst_group_label") : "Grupo / Carpeta lógica"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    TextField {
                        Layout.fillWidth: true
                        text: root.editGroup
                        placeholderText: root.theme ? root.theme.tr("inst_group_ph") : "ej. Modpacks, Técnico, PvP"
                        placeholderTextColor: "#6b7280"
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                        onTextChanged: root.editGroup = text
                        background: Rectangle { height: 38; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        height: 38; radius: 8
                        color: "#0bffffff"
                        border.width: 1
                        border.color: root.editFavorite ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10
                            Rectangle {
                                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                width: 16; height: 16; radius: 4
                                color: root.editFavorite ? (root.theme ? root.theme.accent : "#10b981") : "#14ffffff"
                                border.width: 1
                                border.color: root.editFavorite ? (root.theme ? root.theme.accent : "#10b981") : "#38ffffff"
                                Icon { visible: root.editFavorite; anchors.centerIn: parent; width: 11; height: 11; name: "check"; color: "#ffffff" }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.theme ? root.theme.tr("inst_fav_toggle") : "Marcar como estancia favorita"
                                color: "#e5e7eb"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.editFavorite = !root.editFavorite
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // TAB 2: ICONOS
                ColumnLayout {
                    visible: root.activeTab === "iconos"
                    anchors.fill: parent
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.theme ? root.theme.tr("inst_official_icons") : "Iconos Oficiales de Minecraft"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            height: 30; width: Math.max(150, uploadPngTxt.implicitWidth + 24); radius: 8
                            color: "#14ffffff"; border.width: 1; border.color: "#29ffffff"
                            Text { id: uploadPngTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("inst_upload_png") : "Subir PNG propio..."; color: "#f3f4f6"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: customIconDialog.open() }
                        }
                    }

                    GridView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        cellWidth: 58
                        cellHeight: 58
                        clip: true
                        model: root.presetIcons

                        delegate: Rectangle {
                            width: 50; height: 50; radius: 10
                            readonly property bool active: root.editIcon === modelData
                            color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.24) : "#2210b981") : "#0bffffff"
                            border.width: active ? 2 : 1
                            border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                            InstanceIcon {
                                anchors.fill: parent
                                anchors.margins: 8
                                iconSource: modelData
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.editIcon = modelData
                            }
                        }
                    }
                }

                // TAB 3: JAVA & MEMORY
                ColumnLayout {
                    visible: root.activeTab === "java"
                    anchors.fill: parent
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.theme ? root.theme.tr("inst_ram_max") : "Memoria RAM Máxima (-Xmx)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12 }
                        Item { Layout.fillWidth: true }
                        Text { text: root.editMaxRam + " MB (" + (root.editMaxRam / 1024.0).toFixed(1) + " GB)"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 12; font.bold: true }
                    }
                    Item {
                        id: instSetRamSlider
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        height: 22
                        readonly property real ratio: Math.max(0, Math.min(1, (root.editMaxRam - 1024) / (16384 - 1024)))

                        Rectangle {
                            width: parent.width
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#1fffffff"
                            Rectangle {
                                width: parent.width * instSetRamSlider.ratio
                                height: parent.height
                                radius: 3
                                color: root.theme ? root.theme.accent : "#10b981"
                            }
                        }

                        Rectangle {
                            width: 16; height: 16; radius: 8
                            x: (parent.width - width) * instSetRamSlider.ratio
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.theme ? root.theme.accent : "#10b981"
                            border.width: 2
                            border.color: "#ffffff"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function updateVal(mx) {
                                var r = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                                root.editMaxRam = Math.round((1024 + r * (16384 - 1024)) / 512) * 512
                            }
                            onPressed: function(mouse) { updateVal(mouse.x) }
                            onPositionChanged: function(mouse) { if (pressed) updateVal(mouse.x) }
                        }
                    }

                    Text { text: root.theme ? root.theme.tr("inst_java_path") : "Ruta Ejecutable Java"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    TextField {
                        Layout.fillWidth: true
                        text: root.editJavaPath
                        placeholderText: root.theme ? root.theme.tr("inst_java_ph") : "Autodetectar según versión de Minecraft"
                        placeholderTextColor: "#6b7280"
                        color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11
                        onTextChanged: root.editJavaPath = text
                        background: Rectangle { height: 34; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                    }

                    Text { text: root.theme ? root.theme.tr("jvm_args") : "ARGUMENTOS JVM"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    TextField {
                        Layout.fillWidth: true
                        text: root.editJvmArgs
                        placeholderText: "-XX:+UseG1GC"
                        placeholderTextColor: "#6b7280"
                        color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11
                        onTextChanged: root.editJvmArgs = text
                        background: Rectangle { height: 34; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                    }

                    Item { Layout.fillHeight: true }
                }

                // TAB 4: DISPLAY
                ColumnLayout {
                    visible: root.activeTab === "display"
                    anchors.fill: parent
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Column {
                            spacing: 4
                            Text { text: root.theme ? root.theme.tr("width_px") : "Ancho (px)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                            TextField {
                                width: 130; text: "" + root.editResW; color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 12
                                onTextChanged: if (parseInt(text) > 0) root.editResW = parseInt(text)
                                background: Rectangle { height: 34; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                            }
                        }
                        Column {
                            spacing: 4
                            Text { text: root.theme ? root.theme.tr("height_px") : "Alto (px)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                            TextField {
                                width: 130; text: "" + root.editResH; color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 12
                                onTextChanged: if (parseInt(text) > 0) root.editResH = parseInt(text)
                                background: Rectangle { height: 34; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text { text: root.theme ? root.theme.tr("inst_display_mode") : "Modo de Pantalla"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                height: 34; radius: 8
                                color: "#0bffffff"
                                border.width: 1
                                border.color: root.editFullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8
                                    Rectangle {
                                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                        width: 16; height: 16; radius: 4
                                        color: root.editFullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#14ffffff"
                                        border.width: 1
                                        border.color: root.editFullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#38ffffff"
                                        Icon { visible: root.editFullscreen; anchors.centerIn: parent; width: 11; height: 11; name: "check"; color: "#ffffff" }
                                    }
                                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("inst_fullscreen") : "Pantalla Completa"; color: "#e5e7eb"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; elide: Text.ElideRight }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.editFullscreen = !root.editFullscreen
                                }
                            }
                        }
                    }

                    Text { text: root.theme ? root.theme.tr("autoconnect_label") : "Autoconectar a Servidor (IP:Puerto)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    TextField {
                        Layout.fillWidth: true
                        text: root.editServer
                        placeholderText: "ej. mc.hypixel.net"
                        placeholderTextColor: "#6b7280"
                        color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 12
                        onTextChanged: root.editServer = text
                        background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: "#1affffff" }

            // Footer Actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    height: 36; width: Math.max(96, dupTxt.implicitWidth + 24); radius: 8
                    color: "#0bffffff"; border.width: 1; border.color: "#1fffffff"
                    Text { id: dupTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("duplicate_label") : "Duplicar"; color: "#e5e7eb"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.controller && root.instancesModel) root.controller.duplicate_instance_by_id(root.instancesModel.selected_id)
                            root.isOpen = false
                        }
                    }
                }

                Rectangle {
                    height: 36; width: Math.max(96, delModalTxt.implicitWidth + 24); radius: 8
                    color: "#26ef4444"; border.width: 1; border.color: "#59ef4444"
                    Text { id: delModalTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("delete_label") : "Eliminar"; color: "#fca5a5"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.isOpen = false
                            if (root.instancesModel) root.requestDelete(root.instancesModel.selected_id, root.instancesModel.selected_name)
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Item {
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: Math.max(145, instSaveTxt.implicitWidth + 28)
                    height: 36; width: Math.max(145, instSaveTxt.implicitWidth + 28)

                    SoftGlow {
                        anchors.fill: parent
                        radius: 8
                        blurMax: 22
                        blurAmount: 0.85
                        glowColor: root.theme ? root.theme.accent : "#10b981"
                        glowOpacity: instSaveArea.containsMouse ? 0.55 : 0.30
                    }

                    Rectangle {
                        anchors.fill: parent; radius: 8; clip: true
                        color: instSaveArea.containsMouse ? (root.theme ? root.theme.accentHover : "#34d399") : (root.theme ? root.theme.accent : "#10b981")
                        border.width: 1; border.color: "#44ffffff"
                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 8; anchors.rightMargin: 8; height: 1; color: "#55ffffff" }
                        Text { id: instSaveTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("save_changes") : "Guardar Cambios"; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            id: instSaveArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.update_instance_fields(
                                        root.instancesModel.selected_id,
                                        root.editName,
                                        root.editGroup,
                                        root.editIcon,
                                        root.editFavorite,
                                        root.editMinRam,
                                        root.editMaxRam,
                                        root.editJavaPath,
                                        root.editJvmArgs,
                                        root.editPreLaunch,
                                        root.editPostExit,
                                        root.editServer,
                                        root.editResW,
                                        root.editResH,
                                        root.editFullscreen
                                    )
                                }
                                root.isOpen = false
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
