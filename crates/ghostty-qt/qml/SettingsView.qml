import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel

    signal closeRequested()

    radius: 18
    color: root.theme ? root.theme.bgSurface : "#14171e"
    border.width: 1
    border.color: root.theme ? root.theme.borderSubtle : "#1affffff"
    clip: true

    property string activeSection: "appearance" // "general" | "java" | "memory" | "discord" | "appearance" | "advanced"

    property int minRamMb: 1024
    property int maxRamMb: 4096
    property string selectedJavaPath: ""
    property string jvmArgs: "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200"
    property int resWidth: 854
    property int resHeight: 480
    property bool fullscreen: false
    property string serverConnect: ""
    property string preLaunch: ""
    property string postExit: ""
    property int concurrentDownloads: 10
    property bool discordEnabled: true
    property string discordDetails: "En el menú principal"
    property string discordState: "Explorando estancias"
    property string selectedJavaVendor: "temurin"

    readonly property var javaRuntimes: {
        try {
            return JSON.parse(controller ? controller.java_runtimes_json : "[]")
        } catch (e) {
            return []
        }
    }

    function syncFromModels() {
        if (controller) {
            try {
                var cfg = JSON.parse(controller.config_json || "{}")
                if (cfg.min_ram_mb) minRamMb = cfg.min_ram_mb
                if (cfg.max_ram_mb) maxRamMb = cfg.max_ram_mb
                if (cfg.java_path) selectedJavaPath = cfg.java_path
                if (cfg.jvm_args) jvmArgs = cfg.jvm_args
                if (cfg.concurrent_downloads) concurrentDownloads = cfg.concurrent_downloads
                if (cfg.enable_discord_rpc !== undefined) discordEnabled = cfg.enable_discord_rpc
                if (cfg.discord_Rpc_details) discordDetails = cfg.discord_Rpc_details
                if (cfg.discord_Rpc_state) discordState = cfg.discord_Rpc_state
            } catch (e) {}
        }
        if (instancesModel && instancesModel.selected_id.length > 0) {
            minRamMb = instancesModel.selected_min_ram_mb
            maxRamMb = instancesModel.selected_ram_mb
            if (instancesModel.selected_java_path.length > 0) selectedJavaPath = instancesModel.selected_java_path
            if (instancesModel.selected_jvm_args.length > 0) jvmArgs = instancesModel.selected_jvm_args
            resWidth = instancesModel.selected_res_width
            resHeight = instancesModel.selected_res_height
            fullscreen = instancesModel.selected_fullscreen
            serverConnect = instancesModel.selected_server
            preLaunch = instancesModel.selected_pre_launch
            postExit = instancesModel.selected_post_exit
        }
    }

    function persistTheme() {
        if (root.controller && root.theme) {
            root.controller.save_theme_settings_json(root.theme.toJson())
        }
    }

    function saveAll() {
        persistTheme()
        if (root.controller) {
            root.controller.save_global_settings(
                root.minRamMb,
                root.maxRamMb,
                root.selectedJavaPath,
                root.jvmArgs,
                root.concurrentDownloads,
                root.discordEnabled,
                root.discordDetails,
                root.discordState
            )
            if (root.instancesModel && root.instancesModel.selected_id.length > 0) {
                root.controller.update_instance_fields(
                    root.instancesModel.selected_id,
                    root.instancesModel.selected_name,
                    root.instancesModel.selected_group,
                    root.instancesModel.selected_icon,
                    root.instancesModel.selected_favorite,
                    root.minRamMb,
                    root.maxRamMb,
                    root.selectedJavaPath,
                    root.jvmArgs,
                    root.preLaunch,
                    root.postExit,
                    root.serverConnect,
                    root.resWidth,
                    root.resHeight,
                    root.fullscreen
                )
            }
        }
    }

    Component.onCompleted: syncFromModels()
    onVisibleChanged: if (visible) syncFromModels()

    Connections {
        target: root.controller
        function onConfig_jsonChanged() { root.syncFromModels() }
        function onTheme_settings_jsonChanged() {
            if (root.theme && root.controller) {
                root.theme.loadFromJson(root.controller.theme_settings_json)
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top Bar (transparent background so rounded 18px outer corners stay completely clean!)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            height: 68

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: root.theme ? root.theme.tr("settings_title") : "CONFIGURACIÓN GLOBAL Y DE ESTANCIA"
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 18
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.instancesModel && root.instancesModel.selected_id.length > 0
                            ? ((root.theme ? root.theme.tr("settings_synced") : "Sincronizado con estancia activa: ") + root.instancesModel.selected_name)
                            : (root.theme ? root.theme.tr("settings_global_sub") : "Ajustes de apariencia, Java, memoria RAM y Discord RPC")
                        color: "#9ca3af"
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: rootDirRow.implicitWidth + 22
                    height: 36
                    width: rootDirRow.implicitWidth + 22
                    radius: 10
                    color: rootDirArea.containsMouse ? "#1affffff" : "#0bffffff"
                    border.width: 1
                    border.color: "#1fffffff"

                    Row {
                        id: rootDirRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { width: 14; height: 14; name: "folder"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: root.theme ? root.theme.tr("root_folder") : "Carpeta Raíz"
                            color: "#e5e7eb"
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: rootDirArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.controller) root.controller.open_launcher_folder()
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: saveRow.implicitWidth + 26
                    height: 36
                    width: saveRow.implicitWidth + 26
                    radius: 10
                    color: saveAllArea.containsMouse ? (root.theme ? root.theme.accentHover : "#34d399") : (root.theme ? root.theme.accent : "#10b981")

                    Row {
                        id: saveRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { width: 14; height: 14; name: "check"; color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: root.theme ? root.theme.tr("save_changes") : "Guardar Cambios"
                            color: "#ffffff"
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: saveAllArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.saveAll()
                            root.closeRequested()
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    width: 36; height: 36; radius: 10
                    color: closeSetArea.containsMouse ? "#1affffff" : "#0bffffff"
                    border.width: 1
                    border.color: "#1fffffff"
                    Icon { anchors.centerIn: parent; width: 14; height: 14; name: "x"; color: "#d1d5db" }
                    MouseArea {
                        id: closeSetArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1affffff" }
        }

        // Body: Left Section Nav + Right Scrollable Pane
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Left Navigation Sidebar (transparent background so bottom-left radius:18 corner stays rounded!)
            Item {
                Layout.preferredWidth: 220
                Layout.fillHeight: true

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "general", label: root.theme ? root.theme.tr("sec_general") : "General", icon: "sliders" },
                            { id: "java", label: root.theme ? root.theme.tr("sec_java") : "Java y Ruta", icon: "cpu" },
                            { id: "memory", label: root.theme ? root.theme.tr("sec_memory") : "Memoria RAM", icon: "memory" },
                            { id: "discord", label: root.theme ? root.theme.tr("sec_discord") : "Discord RPC", icon: "activity" },
                            { id: "appearance", label: root.theme ? root.theme.tr("sec_appearance") : "Apariencia", icon: "palette" },
                            { id: "advanced", label: root.theme ? root.theme.tr("sec_advanced") : "Avanzado", icon: "terminal" }
                        ]
                        delegate: Rectangle {
                            width: parent.width
                            height: 38
                            radius: 10
                            readonly property bool active: root.activeSection === modelData.id
                            color: active
                                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.18) : "#2210b981")
                                : (secArea.containsMouse ? "#12ffffff" : "transparent")
                            border.width: active ? 1 : 0
                            border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#10b981"

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                spacing: 10
                                Icon {
                                    width: 15; height: 15; name: modelData.icon
                                    color: parent.parent.active ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af"
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: modelData.label
                                    color: parent.parent.active ? "#ffffff" : "#d1d5db"
                                    font.pixelSize: 12
                                    font.bold: parent.parent.active
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: secArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeSection = modelData.id
                            }
                        }
                    }
                }

                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: "#1affffff" }
            }

            // Right Content Area
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: secCol.implicitHeight + 48
                clip: true

                ColumnLayout {
                    id: secCol
                    width: parent.width - 48
                    x: 24
                    y: 22
                    spacing: 22

                    // SECTION: APPEARANCE
                    ColumnLayout {
                        visible: root.activeSection === "appearance"
                        Layout.fillWidth: true
                        spacing: 20

                        // Theme Presets (5 cards)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: root.theme ? root.theme.tr("theme_base_title") : "Tema Base del Launcher"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Text {
                                text: root.theme ? root.theme.tr("theme_base_sub") : "Selecciona la atmósfera cromática principal de las superficies y paneles."
                                color: "#9ca3af"
                                font.pixelSize: 12
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Repeater {
                                    model: ["obsidian", "cobalt", "ember", "crimson", "teal"]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        height: 76
                                        radius: 12
                                        readonly property var meta: root.theme ? root.theme.presets[modelData] : ({ label: modelData, bgVoid: "#0c0e12", bgElevated: "#1b1f28", accent: "#10b981" })
                                        readonly property bool active: root.theme && root.theme.preset === modelData
                                        color: active ? "#16ffffff" : "#0bffffff"
                                        border.width: active ? 2 : 1
                                        border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            Rectangle {
                                                width: parent.width
                                                height: 32
                                                radius: 6
                                                color: meta.bgVoid
                                                border.width: 1
                                                border.color: "#22ffffff"

                                                Rectangle {
                                                    width: parent.width * 0.48
                                                    height: parent.height - 8
                                                    anchors.right: parent.right
                                                    anchors.rightMargin: 4
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    radius: 4
                                                    color: meta.bgElevated
                                                    border.width: 1
                                                    border.color: meta.accent
                                                }
                                            }

                                            RowLayout {
                                                width: parent.width
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: meta.label
                                                    color: "#f3f4f6"
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                }
                                                Icon {
                                                    visible: active
                                                    width: 12; height: 12; name: "check"
                                                    color: root.theme ? root.theme.accent : "#10b981"
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.theme) {
                                                    root.theme.applyPreset(modelData)
                                                    root.persistTheme()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Accent Color Swatches
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: root.theme ? root.theme.tr("accent_color_title") : "Color de Acento"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 16
                                font.bold: true
                            }

                            Row {
                                spacing: 8
                                Repeater {
                                    model: root.theme ? root.theme.accentSwatches : []
                                    delegate: Rectangle {
                                        height: 32
                                        width: swRow.implicitWidth + 22
                                        radius: 8
                                        readonly property bool active: root.theme && root.theme.accentColor.toLowerCase() === modelData.hex.toLowerCase()
                                        color: active ? "#1fffffff" : "#0bffffff"
                                        border.width: 1
                                        border.color: active ? "#66ffffff" : "#1fffffff"

                                        Row {
                                            id: swRow
                                            anchors.centerIn: parent
                                            spacing: 8
                                            Rectangle {
                                                width: 12; height: 12; radius: 3
                                                color: modelData.hex
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            Text {
                                                text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                                                color: "#f3f4f6"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 11
                                                font.bold: parent.parent.active
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.theme) {
                                                    root.theme.accentColor = modelData.hex
                                                    root.persistTheme()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Typography Selector (all 6 modes + Custom validated family input)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: root.theme ? root.theme.tr("typography_title") : "Tipografía de la Interfaz"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 16
                                font.bold: true
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "minecraft", key: "font_minecraft" },
                                        { id: "pixel", key: "font_pixel" },
                                        { id: "sans", key: "font_sans" },
                                        { id: "mono", key: "font_mono" },
                                        { id: "system", key: "font_system" },
                                        { id: "custom", key: "font_custom" }
                                    ]
                                    delegate: Rectangle {
                                        height: 34
                                        width: fntTxt.implicitWidth + 24
                                        radius: 8
                                        readonly property bool active: root.theme && root.theme.uiFont === modelData.id
                                        color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.20) : "#2210b981") : "#0bffffff"
                                        border.width: 1
                                        border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                        Text {
                                            id: fntTxt
                                            anchors.centerIn: parent
                                            text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                                            color: "#f3f4f6"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 11
                                            font.bold: parent.active
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.theme) {
                                                    root.theme.uiFont = modelData.id
                                                    root.persistTheme()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                visible: root.theme && root.theme.uiFont === "custom"
                                Layout.fillWidth: true
                                spacing: 10

                                TextField {
                                    Layout.fillWidth: true
                                    text: root.theme ? root.theme.customFontFamily : ""
                                    placeholderText: root.theme ? root.theme.tr("font_custom_ph") : "Nombre exacto de fuente..."
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 12
                                    onTextChanged: {
                                        if (root.theme && root.theme.customFontFamily !== text) {
                                            root.theme.customFontFamily = text
                                        }
                                    }
                                    onEditingFinished: root.persistTheme()
                                    background: Rectangle { height: 34; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }

                                Rectangle {
                                    height: 28
                                    width: fValidTxt.implicitWidth + 18
                                    radius: 7
                                    color: (root.theme && root.theme.isCustomFontValid) ? "#2210b981" : "#22f59e0b"
                                    border.width: 1
                                    border.color: (root.theme && root.theme.isCustomFontValid) ? "#5910b981" : "#59f59e0b"
                                    Text {
                                        id: fValidTxt
                                        anchors.centerIn: parent
                                        text: (root.theme && root.theme.isCustomFontValid)
                                            ? (root.theme ? root.theme.tr("font_found") : "Encontrada")
                                            : (root.theme ? root.theme.tr("font_not_found") : "No encontrada")
                                        color: (root.theme && root.theme.isCustomFontValid) ? "#6ee7b7" : "#fcd34d"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }
                            }
                        }

                        // Minecraft Particles Controls
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                Column {
                                    Layout.fillWidth: true
                                    Text {
                                        text: root.theme ? root.theme.tr("particles_title") : "Partículas Oficiales de Minecraft"
                                        color: "#f3f4f6"
                                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                        font.pixelSize: 16
                                        font.bold: true
                                    }
                                    Text {
                                        text: root.theme ? root.theme.tr("particles_sub") : "Sprites pixel-art originales que emergen desde el borde inferior en reposo y al iniciar."
                                        color: "#9ca3af"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 11
                                    }
                                }

                                Rectangle {
                                    Layout.preferredHeight: 30
                                    Layout.preferredWidth: prevRow.implicitWidth + 20
                                    height: 30
                                    width: prevRow.implicitWidth + 20
                                    radius: 8
                                    color: "#14ffffff"
                                    border.width: 1
                                    border.color: root.theme ? root.theme.accent : "#10b981"

                                    Row {
                                        id: prevRow
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Icon { width: 12; height: 12; name: "play"; filled: true; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: root.theme ? root.theme.tr("test_wave") : "Probar ola"; color: "#f3f4f6"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.controller) root.controller.trigger_burst("preview")
                                    }
                                }
                            }

                            // Toggles (Custom Animated Switches — zero default white square CheckBox!)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Repeater {
                                    model: [
                                        { key: "particlesEnabled", tKey: "particle_toggle_main", sKey: "particle_toggle_main_sub" },
                                        { key: "particlesIdleEnabled", tKey: "particle_toggle_idle", sKey: "particle_toggle_idle_sub" },
                                        { key: "launchBurstEnabled", tKey: "particle_toggle_burst", sKey: "particle_toggle_burst_sub" }
                                    ]
                                    delegate: Rectangle {
                                        readonly property bool isChecked: root.theme ? !!root.theme[modelData.key] : true
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 68
                                        height: 68
                                        radius: 10
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: isChecked ? (root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#10b981") : "#1affffff"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 11
                                            spacing: 8

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr(modelData.tKey) : ""; color: "#f3f4f6"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                                                Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr(modelData.sKey) : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                                            }

                                            // Custom Animated Toggle Switch (38x20)
                                            Rectangle {
                                                Layout.preferredWidth: 38
                                                Layout.preferredHeight: 20
                                                width: 38; height: 20; radius: 10
                                                color: isChecked ? (root.theme ? root.theme.accent : "#10b981") : "#26ffffff"

                                                Rectangle {
                                                    width: 14; height: 14; radius: 7
                                                    y: 3
                                                    x: isChecked ? 21 : 3
                                                    color: "#ffffff"
                                                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.theme) {
                                                    root.theme[modelData.key] = !isChecked
                                                    root.persistTheme()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Particle Pack & Density
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text { text: root.theme ? root.theme.tr("particle_style") : "Estilo de partículas"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                                    Flow {
                                        width: parent.width
                                        spacing: 6
                                        Repeater {
                                            model: [
                                                { id: "cherry", key: "pack_cherry" },
                                                { id: "crit", key: "pack_crit" },
                                                { id: "potion", key: "pack_potion" },
                                                { id: "enchant", key: "pack_enchant" },
                                                { id: "items", key: "pack_items" },
                                                { id: "all", key: "pack_all" }
                                            ]
                                            delegate: Rectangle {
                                                height: 28
                                                width: pkTxt.implicitWidth + 18
                                                radius: 7
                                                readonly property bool active: root.theme && root.theme.particlePack === modelData.id
                                                color: active ? (root.theme ? root.theme.accent : "#10b981") : "#0bffffff"
                                                border.width: 1
                                                border.color: active ? "transparent" : "#1fffffff"
                                                Text {
                                                    id: pkTxt
                                                    anchors.centerIn: parent
                                                    text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                                                    color: parent.active ? "#ffffff" : "#d1d5db"
                                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                    font.pixelSize: 11
                                                    font.bold: parent.active
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.theme) {
                                                            root.theme.particlePack = modelData.id
                                                            root.persistTheme()
                                                        }
                                                        if (root.controller) root.controller.trigger_burst("preview")
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Column {
                                    Layout.preferredWidth: 260
                                    spacing: 6
                                    Text { text: root.theme ? root.theme.tr("density_label") : "Densidad"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                                    Row {
                                        spacing: 6
                                        Repeater {
                                            model: [
                                                { id: "subtle", key: "density_subtle" },
                                                { id: "normal", key: "density_normal" },
                                                { id: "vivid", key: "density_vivid" }
                                            ]
                                            delegate: Rectangle {
                                                height: 28
                                                width: 78
                                                radius: 7
                                                readonly property bool active: root.theme && root.theme.particleDensity === modelData.id
                                                color: active ? (root.theme ? root.theme.accent : "#10b981") : "#0bffffff"
                                                border.width: 1
                                                border.color: active ? "transparent" : "#1fffffff"
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                                                    color: parent.active ? "#ffffff" : "#d1d5db"
                                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                    font.pixelSize: 11
                                                    font.bold: parent.active
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.theme) {
                                                            root.theme.particleDensity = modelData.id
                                                            root.persistTheme()
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // SECTION: GENERAL
                    ColumnLayout {
                        visible: root.activeSection === "general"
                        Layout.fillWidth: true
                        spacing: 18

                        Text {
                            text: root.theme ? root.theme.tr("lang_res_title") : "Idioma y Resolución de Ventana"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                            font.pixelSize: 16
                            font.bold: true
                        }

                        Row {
                            spacing: 10
                            Repeater {
                                model: [
                                    { id: "es", label: "Español (ES)" },
                                    { id: "en", label: "English (EN)" }
                                ]
                                delegate: Rectangle {
                                    height: 36
                                    width: 140
                                    radius: 10
                                    readonly property bool active: root.theme && root.theme.language === modelData.id
                                    color: active ? (root.theme ? root.theme.accent : "#10b981") : "#0bffffff"
                                    border.width: 1
                                    border.color: active ? "transparent" : "#1fffffff"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: "#ffffff"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.theme) {
                                                root.theme.language = modelData.id
                                                root.persistTheme()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // UI Scale Selector (90% / 100% / 108% / 115%)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: root.theme ? root.theme.tr("ui_scale_title") : "Escala de la Interfaz"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 15
                                font.bold: true
                            }
                            Text {
                                text: root.theme ? root.theme.tr("ui_scale_sub") : "Reescala toda la interfaz para adaptarla a tu monitor."
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Repeater {
                                    model: [
                                        { val: 0.90, key: "scale_compact", pct: "90%" },
                                        { val: 1.00, key: "scale_standard", pct: "100%" },
                                        { val: 1.08, key: "scale_comfortable", pct: "108%" },
                                        { val: 1.15, key: "scale_wide", pct: "115%" }
                                    ]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 54
                                        height: 54
                                        radius: 10
                                        readonly property bool active: root.theme && Math.abs(root.theme.uiScale - modelData.val) < 0.01
                                        color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.18) : "#2210b981") : "#0bffffff"
                                        border.width: active ? 1.5 : 1
                                        border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.margins: 12
                                            spacing: 2

                                            RowLayout {
                                                width: parent.width
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: root.theme ? root.theme.tr(modelData.key) : modelData.key
                                                    color: "#f3f4f6"
                                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Icon {
                                                    visible: active
                                                    width: 13; height: 13; name: "check"
                                                    color: root.theme ? root.theme.accent : "#10b981"
                                                }
                                            }
                                            Text {
                                                text: modelData.pct
                                                color: active ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af"
                                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                                font.pixelSize: 11
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.theme) {
                                                    root.theme.uiScale = modelData.val
                                                    root.persistTheme()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Column {
                                spacing: 4
                                Text { text: root.theme ? root.theme.tr("width_px") : "Ancho (px)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                                TextField {
                                    width: 140
                                    text: "" + root.resWidth
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 12
                                    onTextChanged: if (parseInt(text) > 0) root.resWidth = parseInt(text)
                                    background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                            }

                            Column {
                                spacing: 4
                                Text { text: root.theme ? root.theme.tr("height_px") : "Alto (px)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                                TextField {
                                    width: 140
                                    text: "" + root.resHeight
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 12
                                    onTextChanged: if (parseInt(text) > 0) root.resHeight = parseInt(text)
                                    background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text { text: root.theme ? root.theme.tr("window_mode") : "Modo de Ventana"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    height: 36
                                    radius: 8
                                    color: "#0bffffff"
                                    border.width: 1
                                    border.color: root.fullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 10

                                        // Custom 16x16 Checkbox (zero white box overlap!)
                                        Rectangle {
                                            Layout.preferredWidth: 16
                                            Layout.preferredHeight: 16
                                            width: 16; height: 16; radius: 4
                                            color: root.fullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#14ffffff"
                                            border.width: 1
                                            border.color: root.fullscreen ? (root.theme ? root.theme.accent : "#10b981") : "#38ffffff"

                                            Icon {
                                                visible: root.fullscreen
                                                anchors.centerIn: parent
                                                width: 11; height: 11
                                                name: "check"
                                                color: "#ffffff"
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.theme ? root.theme.tr("fullscreen_opt") : "Iniciar en Pantalla Completa (Fullscreen)"
                                            color: "#e5e7eb"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 12
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.fullscreen = !root.fullscreen
                                    }
                                }
                            }
                        }

                        // Direct Server Connection & Legal Notice Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92
                            height: 92
                            radius: 12
                            color: "#08ffffff"
                            border.width: 1
                            border.color: "#1affffff"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 8
                                Text { text: root.theme ? root.theme.tr("autoconnect_label") : "Auto-conectar a Servidor (IP:Puerto)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                                TextField {
                                    Layout.fillWidth: true
                                    text: root.serverConnect
                                    placeholderText: root.theme ? root.theme.tr("autoconnect_ph") : "Ej: play.hypixel.net:25565 (Opcional)"
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 12
                                    onTextChanged: root.serverConnect = text
                                    background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 74
                            height: 74
                            radius: 12
                            color: "#08ffffff"
                            border.width: 1
                            border.color: "#1affffff"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 4
                                Text { text: root.theme ? root.theme.tr("legal_title") : "AVISO LEGAL Y MARCA REGISTRADA"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }
                                Text {
                                    Layout.fillWidth: true
                                    text: root.theme ? root.theme.tr("legal_desc") : "\"Minecraft\" es una marca registrada de Mojang Synergies AB."
                                    color: "#9ca3af"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }

                    // SECTION: JAVA
                    ColumnLayout {
                        visible: root.activeSection === "java"
                        Layout.fillWidth: true
                        spacing: 16

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: root.theme ? root.theme.tr("java_section_title") : "Entornos Java Detectados y Descarga Oficial"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: Math.max(140, scanJvmTxt.implicitWidth + 24)
                                height: 32
                                width: Math.max(140, scanJvmTxt.implicitWidth + 24)
                                radius: 8
                                color: "#14ffffff"
                                border.width: 1
                                border.color: "#24ffffff"
                                Text {
                                    id: scanJvmTxt
                                    anchors.centerIn: parent
                                    text: (root.controller && root.controller.is_scanning_java)
                                        ? (root.theme ? root.theme.tr("scanning") : "Escaneando...")
                                        : (root.theme ? root.theme.tr("rescan_jvms") : "Re-escanear JVMs")
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.detect_java()
                                }
                            }
                        }

                        TextField {
                            Layout.fillWidth: true
                            text: root.selectedJavaPath
                            placeholderText: root.theme ? root.theme.tr("java_path_ph") : "Ruta al binario java..."
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 12
                            onTextChanged: root.selectedJavaPath = text
                            background: Rectangle { height: 38; radius: 10; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        Repeater {
                            model: root.javaRuntimes
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                height: 46
                                radius: 10
                                readonly property bool active: root.selectedJavaPath === modelData.path
                                color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.16) : "#2210b981") : "#08ffffff"
                                border.width: 1
                                border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1affffff"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { Layout.fillWidth: true; text: "Java " + modelData.major_version + " (" + modelData.version + ")"; color: "#f3f4f6"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight }
                                        Text { Layout.fillWidth: true; text: modelData.path; color: "#9ca3af"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10; elide: Text.ElideMiddle }
                                    }
                                    Text {
                                        visible: active
                                        text: root.theme ? root.theme.tr("selected_badge") : "SELECCIONADO"
                                        color: root.theme ? root.theme.accent : "#10b981"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedJavaPath = modelData.path
                                }
                            }
                        }

                        // Download Official Java Runtime
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92
                            height: 92
                            radius: 12
                            color: "#0bffffff"
                            border.width: 1
                            border.color: "#1fffffff"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                Text {
                                    text: root.theme ? root.theme.tr("download_java_official") : "Descargar Runtime Oficial (Adoptium Temurin / Azul Zulu)"
                                    color: "#e5e7eb"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Row {
                                    spacing: 8
                                    Repeater {
                                        model: [8, 17, 21, 25]
                                        delegate: Rectangle {
                                            height: 32
                                            width: 125
                                            radius: 8
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            Text {
                                                anchors.centerIn: parent
                                                text: (root.controller && root.controller.is_downloading_java)
                                                    ? (root.theme ? root.theme.tr("installing_short") : "Instalando...")
                                                    : ((root.theme ? root.theme.tr("install_java_prefix") : "Instalar Java ") + modelData)
                                                color: "#ffffff"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.controller) root.controller.download_java_runtime(root.selectedJavaVendor, modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // SECTION: MEMORY
                    ColumnLayout {
                        visible: root.activeSection === "memory"
                        Layout.fillWidth: true
                        spacing: 16

                        Text {
                            text: root.theme ? root.theme.tr("ram_section_title") : "Asignación de Memoria RAM y Flags JVM"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                            font.pixelSize: 16
                            font.bold: true
                        }

                        // 32-Segment Visual RAM Bar
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 16
                            spacing: 3
                            Repeater {
                                model: 32
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 3
                                    readonly property real segRatio: (index + 1) / 32.0
                                    readonly property real maxRatio: root.maxRamMb / 16384.0
                                    color: segRatio <= maxRatio
                                        ? (root.theme ? root.theme.accent : "#10b981")
                                        : (segRatio <= 0.75 ? "#18ffffff" : "#26ef4444")
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: root.theme ? root.theme.tr("ram_max_label") : "Memoria Máxima (-Xmx)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.maxRamMb + " MB (" + (root.maxRamMb / 1024.0).toFixed(1) + " GB)"
                                color: root.theme ? root.theme.accent : "#10b981"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        // Custom Smooth RAM Slider
                        Item {
                            id: customMemSlider
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            height: 22
                            readonly property real ratio: Math.max(0, Math.min(1, (root.maxRamMb - 1024) / (16384 - 1024)))

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#1fffffff"
                                Rectangle {
                                    width: parent.width * customMemSlider.ratio
                                    height: parent.height
                                    radius: 3
                                    color: root.theme ? root.theme.accent : "#10b981"
                                }
                            }

                            Rectangle {
                                width: 16; height: 16; radius: 8
                                x: (parent.width - width) * customMemSlider.ratio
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
                                    var v = Math.round((1024 + r * (16384 - 1024)) / 512) * 512
                                    root.maxRamMb = v
                                }
                                onPressed: function(mouse) { updateVal(mouse.x) }
                                onPositionChanged: function(mouse) { if (pressed) updateVal(mouse.x) }
                            }
                        }

                        Text { text: root.theme ? root.theme.tr("gc_profiles_title") : "Perfiles de Recolector de Basura (GC) & Argumentos JVM"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { key: "gc_g1", flags: "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions -XX:+DisableExplicitGC -XX:+AlwaysPreTouch" },
                                    { key: "gc_shenandoah", flags: "-XX:+UnlockExperimentalVMOptions -XX:+UseShenandoahGC -XX:ShenandoahGCHeuristics=compact -XX:+AlwaysPreTouch" },
                                    { key: "gc_zgc", flags: "-XX:+UseZGC -XX:+ZGenerational -XX:+AlwaysPreTouch -XX:+DisableExplicitGC" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    height: 34
                                    radius: 8
                                    readonly property bool matched: root.jvmArgs.indexOf(modelData.flags.substring(0, 14)) >= 0
                                    color: matched ? (root.theme ? root.theme.rgba(root.theme.accent, 0.18) : "#2210b981") : "#0bffffff"
                                    border.width: 1
                                    border.color: matched ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.theme ? root.theme.tr(modelData.key) : modelData.key
                                        color: parent.matched ? "#ffffff" : "#d1d5db"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 11
                                        font.bold: parent.matched
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.jvmArgs = modelData.flags
                                    }
                                }
                            }
                        }

                        TextField {
                            Layout.fillWidth: true
                            text: root.jvmArgs
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 11
                            onTextChanged: root.jvmArgs = text
                            background: Rectangle { height: 38; radius: 10; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }
                    }

                    // SECTION: DISCORD RPC
                    ColumnLayout {
                        visible: root.activeSection === "discord"
                        Layout.fillWidth: true
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: root.theme ? root.theme.tr("discord_title") : "Discord Rich Presence Personalizado"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                    font.pixelSize: 16
                                    font.bold: true
                                }
                                Text {
                                    text: root.theme ? root.theme.tr("discord_sub") : "Muestra tu actividad de GhosttyLauncher en tiempo real dentro de Discord"
                                    color: "#9ca3af"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                }
                            }

                            // Custom Animated Toggle Switch (zero white square overlap!)
                            Rectangle {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 22
                                width: 42; height: 22; radius: 11
                                color: root.discordEnabled ? (root.theme ? root.theme.accent : "#10b981") : "#26ffffff"

                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    y: 3
                                    x: root.discordEnabled ? 23 : 3
                                    color: "#ffffff"
                                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.discordEnabled = !root.discordEnabled
                                }
                            }
                        }

                        TextField {
                            Layout.fillWidth: true
                            text: root.discordDetails
                            placeholderText: root.theme ? root.theme.tr("discord_details_ph") : "Detalles (ej. Jugando Minecraft)"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 12
                            onTextChanged: root.discordDetails = text
                            background: Rectangle { height: 38; radius: 10; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        TextField {
                            Layout.fillWidth: true
                            text: root.discordState
                            placeholderText: root.theme ? root.theme.tr("discord_state_ph") : "Estado secundario"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 12
                            onTextChanged: root.discordState = text
                            background: Rectangle { height: 38; radius: 10; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        // Live Discord Profile Preview Card
                        Rectangle {
                            Layout.preferredWidth: 360
                            Layout.preferredHeight: 92
                            width: 360; height: 92; radius: 12
                            color: "#111214"
                            border.width: 1
                            border.color: "#24ffffff"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                Text {
                                    text: root.theme ? root.theme.tr("discord_playing_game") : "JUGANDO A UN JUEGO"
                                    color: "#949ba4"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.6
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 48
                                        Layout.preferredHeight: 48
                                        width: 48; height: 48; radius: 10
                                        color: "#1e1f22"
                                        Image {
                                            anchors.centerIn: parent
                                            width: 34; height: 34
                                            source: "qrc:/qt/qml/com/ghostty/launcher/assets/ghostty-96.png"
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                        }
                                        Rectangle {
                                            width: 12; height: 12; radius: 6
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: -2
                                            color: "#23a55a"
                                            border.width: 2
                                            border.color: "#111214"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text { text: "Ghostty Launcher"; color: "#f2f3f5"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                                        Text { Layout.fillWidth: true; text: root.discordDetails; color: "#dbdee1"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight }
                                        Text { Layout.fillWidth: true; text: root.discordState; color: "#23a55a"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10; elide: Text.ElideRight }
                                    }
                                }
                            }
                        }
                    }

                    // SECTION: ADVANCED
                    ColumnLayout {
                        visible: root.activeSection === "advanced"
                        Layout.fillWidth: true
                        spacing: 14

                        Text {
                            text: root.theme ? root.theme.tr("hooks_net_title") : "Hooks de Ejecución y Red"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                            font.pixelSize: 16
                            font.bold: true
                        }

                        Text { text: root.theme ? root.theme.tr("pre_launch_label") : "Comando Pre-Lanzamiento"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        TextField {
                            Layout.fillWidth: true
                            text: root.preLaunch
                            placeholderText: root.theme ? root.theme.tr("pre_launch_ph") : "ej. gamemoderun, mangohud"
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 12
                            onTextChanged: root.preLaunch = text
                            background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        Text { text: root.theme ? root.theme.tr("post_exit_label") : "Comando Post-Cierre"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        TextField {
                            Layout.fillWidth: true
                            text: root.postExit
                            placeholderText: root.theme ? root.theme.tr("post_exit_ph") : "ej. backup-world.sh"
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 12
                            onTextChanged: root.postExit = text
                            background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: root.theme ? root.theme.tr("concurrent_dl") : "Descargas simultáneas:"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Text { text: root.concurrentDownloads + (root.theme ? root.theme.tr("threads_unit") : " hilos"); color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 12; font.bold: true }
                        }

                        // Custom Smooth Concurrent Downloads Slider
                        Item {
                            id: customDlSlider
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            height: 22
                            readonly property real ratio: Math.max(0, Math.min(1, (root.concurrentDownloads - 2) / 30.0))

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#1fffffff"
                                Rectangle {
                                    width: parent.width * customDlSlider.ratio
                                    height: parent.height
                                    radius: 3
                                    color: root.theme ? root.theme.accent : "#10b981"
                                }
                            }

                            Rectangle {
                                width: 16; height: 16; radius: 8
                                x: (parent.width - width) * customDlSlider.ratio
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
                                    root.concurrentDownloads = Math.round(2 + r * 30)
                                }
                                onPressed: function(mouse) { updateVal(mouse.x) }
                                onPositionChanged: function(mouse) { if (pressed) updateVal(mouse.x) }
                            }
                        }
                    }
                }
            }
        }
    }
}
