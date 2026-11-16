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
                                                text: modelData.label
                                                color: "#f3f4f6"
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

                        // Typography Selector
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

                            Row {
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "minecraft", label: "Minecraft (Oficial)" },
                                        { id: "pixel", label: "Pixel Títulos + Sans" },
                                        { id: "sans", label: "Sans Moderna" },
                                        { id: "mono", label: "JetBrains Mono" }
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
                                            text: modelData.label
                                            color: "#f3f4f6"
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
                                        text: "Partículas Oficiales de Minecraft"
                                        color: "#f3f4f6"
                                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                        font.pixelSize: 16
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Sprites pixel-art originales que emergen desde el borde inferior en reposo y al iniciar."
                                        color: "#9ca3af"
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
                                        Text { text: "Probar ola"; color: "#f3f4f6"; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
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
                                        { key: "particlesEnabled", title: "Activar sistema de partículas", sub: "Habilita el lienzo global de partículas" },
                                        { key: "particlesIdleEnabled", title: "Flujo continuo en reposo", sub: "Partículas ascendiendo suavemente en el fondo" },
                                        { key: "launchBurstEnabled", title: "Ola al pulsar Jugar", sub: "Ráfaga de partículas al lanzar o instalar" }
                                    ]
                                    delegate: Rectangle {
                                        readonly property bool isChecked: root.theme ? !!root.theme[modelData.key] : true
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 54
                                        height: 54
                                        radius: 10
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: isChecked ? (root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#10b981") : "#1affffff"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 10

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Text { Layout.fillWidth: true; text: modelData.title; color: "#f3f4f6"; font.pixelSize: 11; font.bold: true; elide: Text.ElideRight }
                                                Text { Layout.fillWidth: true; text: modelData.sub; color: "#9ca3af"; font.pixelSize: 10; elide: Text.ElideRight }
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
                                    Text { text: "Estilo de partículas"; color: "#d1d5db"; font.pixelSize: 11; font.bold: true }
                                    Flow {
                                        width: parent.width
                                        spacing: 6
                                        Repeater {
                                            model: [
                                                { id: "cherry", label: "Flores de Cerezo" },
                                                { id: "crit", label: "Críticos" },
                                                { id: "potion", label: "Pociones" },
                                                { id: "enchant", label: "Runas de Mesa" },
                                                { id: "items", label: "Corazones & Notas" },
                                                { id: "all", label: "Mix Minecraft" }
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
                                                    text: modelData.label
                                                    color: parent.active ? "#ffffff" : "#d1d5db"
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
                                    Text { text: "Densidad"; color: "#d1d5db"; font.pixelSize: 11; font.bold: true }
                                    Row {
                                        spacing: 6
                                        Repeater {
                                            model: [
                                                { id: "subtle", label: "Sutil" },
                                                { id: "normal", label: "Normal" },
                                                { id: "vivid", label: "Vívido" }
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
                                                    text: modelData.label
                                                    color: parent.active ? "#ffffff" : "#d1d5db"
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
                            text: "Idioma y Resolución de Ventana"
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

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Column {
                                spacing: 4
                                Text { text: "Ancho (px)"; color: "#9ca3af"; font.pixelSize: 11 }
                                TextField {
                                    width: 140
                                    text: "" + root.resWidth
                                    color: "#f3f4f6"
                                    font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                    font.pixelSize: 12
                                    onTextChanged: if (parseInt(text) > 0) root.resWidth = parseInt(text)
                                    background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                            }

                            Column {
                                spacing: 4
                                Text { text: "Alto (px)"; color: "#9ca3af"; font.pixelSize: 11 }
                                TextField {
                                    width: 140
                                    text: "" + root.resHeight
                                    color: "#f3f4f6"
                                    font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                    font.pixelSize: 12
                                    onTextChanged: if (parseInt(text) > 0) root.resHeight = parseInt(text)
                                    background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text { text: "Modo de Ventana"; color: "#9ca3af"; font.pixelSize: 11 }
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
                                            text: "Iniciar en Pantalla Completa (Fullscreen)"
                                            color: "#e5e7eb"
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
                                Text { text: "Auto-conectar a Servidor (IP:Puerto)"; color: "#d1d5db"; font.pixelSize: 12; font.bold: true }
                                TextField {
                                    Layout.fillWidth: true
                                    text: root.serverConnect
                                    placeholderText: "Ej: play.hypixel.net:25565 (Opcional)"
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
                                Text { text: "AVISO LEGAL Y MARCA REGISTRADA"; color: "#9ca3af"; font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace"); font.pixelSize: 10; font.bold: true }
                                Text {
                                    Layout.fillWidth: true
                                    text: "\"Minecraft\" es una marca registrada de Mojang Synergies AB. Ghostty Launcher es un proyecto independiente y no está afiliado con Mojang Studios ni Microsoft."
                                    color: "#9ca3af"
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
                                text: "Entornos Java Detectados y Descarga Oficial"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Rectangle {
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: 140
                                height: 32
                                width: 140
                                radius: 8
                                color: "#14ffffff"
                                border.width: 1
                                border.color: "#24ffffff"
                                Text {
                                    anchors.centerIn: parent
                                    text: (root.controller && root.controller.is_scanning_java) ? "Escaneando..." : "Re-escanear JVMs"
                                    color: "#f3f4f6"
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
                            placeholderText: "Ruta al binario java (vacío = autodetectar según versión de Minecraft)"
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
                                        Text { Layout.fillWidth: true; text: "Java " + modelData.major_version + " (" + modelData.version + ")"; color: "#f3f4f6"; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight }
                                        Text { Layout.fillWidth: true; text: modelData.path; color: "#9ca3af"; font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace"); font.pixelSize: 10; elide: Text.ElideMiddle }
                                    }
                                    Text {
                                        visible: active
                                        text: "SELECCIONADO"
                                        color: root.theme ? root.theme.accent : "#10b981"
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
                                    text: "Descargar Runtime Oficial (Adoptium Temurin / Azul Zulu)"
                                    color: "#e5e7eb"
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
                                                text: (root.controller && root.controller.is_downloading_java) ? "Instalando..." : ("Instalar Java " + modelData)
                                                color: "#ffffff"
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
                            text: "Asignación de Memoria RAM y Flags JVM"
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
                            Text { text: "Memoria Máxima (-Xmx)"; color: "#d1d5db"; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.maxRamMb + " MB (" + (root.maxRamMb / 1024.0).toFixed(1) + " GB)"
                                color: root.theme ? root.theme.accent : "#10b981"
                                font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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

                        Text { text: "Perfiles de Recolector de Basura (GC) & Argumentos JVM"; color: "#d1d5db"; font.pixelSize: 12; font.bold: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { label: "G1GC (Aikar Standard)", flags: "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200 -XX:+UnlockExperimentalVMOptions -XX:+DisableExplicitGC -XX:+AlwaysPreTouch" },
                                    { label: "Shenandoah (Baja Latencia)", flags: "-XX:+UnlockExperimentalVMOptions -XX:+UseShenandoahGC -XX:ShenandoahGCHeuristics=compact -XX:+AlwaysPreTouch" },
                                    { label: "ZGC Generacional (Java 21+)", flags: "-XX:+UseZGC -XX:+ZGenerational -XX:+AlwaysPreTouch -XX:+DisableExplicitGC" }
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
                                        text: modelData.label
                                        color: parent.matched ? "#ffffff" : "#d1d5db"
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
                            font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
                                    text: "Discord Rich Presence Personalizado"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                    font.pixelSize: 16
                                    font.bold: true
                                }
                                Text {
                                    text: "Muestra tu actividad de GhosttyLauncher en tiempo real dentro de Discord"
                                    color: "#9ca3af"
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
                            placeholderText: "Detalles (ej. Jugando Minecraft)"
                            color: "#f3f4f6"
                            font.pixelSize: 12
                            onTextChanged: root.discordDetails = text
                            background: Rectangle { height: 38; radius: 10; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        TextField {
                            Layout.fillWidth: true
                            text: root.discordState
                            placeholderText: "Estado secundario"
                            color: "#f3f4f6"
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
                                    text: "JUGANDO A UN JUEGO"
                                    color: "#949ba4"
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
                                        Text { text: "Ghostty Launcher"; color: "#f2f3f5"; font.pixelSize: 12; font.bold: true }
                                        Text { Layout.fillWidth: true; text: root.discordDetails; color: "#dbdee1"; font.pixelSize: 11; elide: Text.ElideRight }
                                        Text { Layout.fillWidth: true; text: root.discordState; color: "#23a55a"; font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace"); font.pixelSize: 10; elide: Text.ElideRight }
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
                            text: "Hooks de Ejecución y Red"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                            font.pixelSize: 16
                            font.bold: true
                        }

                        Text { text: "Comando Pre-Lanzamiento"; color: "#d1d5db"; font.pixelSize: 11 }
                        TextField {
                            Layout.fillWidth: true
                            text: root.preLaunch
                            placeholderText: "ej. gamemoderun, mangohud"
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                            font.pixelSize: 12
                            onTextChanged: root.preLaunch = text
                            background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        Text { text: "Comando Post-Cierre"; color: "#d1d5db"; font.pixelSize: 11 }
                        TextField {
                            Layout.fillWidth: true
                            text: root.postExit
                            placeholderText: "ej. backup-world.sh"
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                            font.pixelSize: 12
                            onTextChanged: root.postExit = text
                            background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Descargas simultáneas:"; color: "#d1d5db"; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Text { text: root.concurrentDownloads + " hilos"; color: root.theme ? root.theme.accent : "#10b981"; font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace"); font.pixelSize: 12; font.bold: true }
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
