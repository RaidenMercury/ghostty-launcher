import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"
import "settings"

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel

    signal closeRequested()

    radius: 14
    color: root.theme ? root.theme.bgSurface : "#12151b"
    border.width: 1
    border.color: root.theme ? root.theme.borderStrong : "#1fffffff"
    clip: true

    property string activeSection: "general" // "general" | "java" | "memory" | "discord" | "appearance" | "advanced"
    property int minRamMb: 1024
    property int maxRamMb: 4096
    property string selectedJavaPath: ""
    property string jvmArgs: "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200"
    property int resWidth: 1920
    property int resHeight: 1080
    property bool fullscreen: false
    property string serverConnect: ""
    property string preLaunch: ""
    property string postExit: ""
    property int concurrentDownloads: 10
    property bool discordEnabled: true
    property string discordDetails: "En el menú principal"
    property string discordState: "Explorando estancias"
    property string selectedJavaVendor: "temurin"
    property string closeBehavior: "keep"

    readonly property var javaRuntimes: {
        try { return JSON.parse(controller ? controller.java_runtimes_json : "[]") }
        catch (e) { return [] }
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
        if (root.controller && root.theme) root.controller.save_theme_settings_json(root.theme.toJson())
    }

    function saveAll() {
        persistTheme()
        if (root.controller) {
            root.controller.save_global_settings(root.minRamMb, root.maxRamMb, root.selectedJavaPath, root.jvmArgs, root.concurrentDownloads, root.discordEnabled, root.discordDetails, root.discordState)
            if (root.instancesModel && root.instancesModel.selected_id.length > 0) {
                root.controller.update_instance_fields(root.instancesModel.selected_id, root.instancesModel.selected_name, root.instancesModel.selected_group, root.instancesModel.selected_icon, root.instancesModel.selected_favorite, root.minRamMb, root.maxRamMb, root.selectedJavaPath, root.jvmArgs, root.preLaunch, root.postExit, root.serverConnect, root.resWidth, root.resHeight, root.fullscreen)
            }
        }
    }

    Component.onCompleted: syncFromModels()
    onVisibleChanged: if (visible) syncFromModels()

    Connections {
        target: root.controller
        function onConfig_jsonChanged() { root.syncFromModels() }
        function onTheme_settings_jsonChanged() {
            if (root.theme && root.controller) root.theme.loadFromJson(root.controller.theme_settings_json)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header superior idéntico a 04_wk_settings_general.png
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 22; anchors.rightMargin: 20; spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text {
                        text: root.theme ? root.theme.tr("settings_title") : "CONFIGURACIÓN DEL LAUNCHER & ENTORNO"
                        color: "#f4f6f9"; font.family: root.theme ? root.theme.displayFont : "Sans Serif"; font.pixelSize: 16; font.weight: Font.Bold
                    }
                    Text {
                        text: (root.instancesModel && root.instancesModel.selected_id.length > 0)
                            ? ("Perfil vinculado: " + root.instancesModel.selected_name + " (" + root.instancesModel.selected_loader + " " + root.instancesModel.selected_version + ")")
                            : (root.theme ? root.theme.tr("settings_global_sub") : "Ajustes de apariencia, Java, memoria RAM y Discord RPC")
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight
                    }
                }

                GhostButton {
                    theme: root.theme; variant: "primary"; buttonHeight: 34; cornerRadius: 9; iconName: "save"; horizontalPadding: 15
                    text: root.theme ? root.theme.tr("save_changes") : "Guardar"
                    onClicked: { root.saveAll(); root.closeRequested() }
                }
                GhostButton {
                    theme: root.theme; compact: true; buttonHeight: 34; cornerRadius: 9; iconName: "close"; pixelSize: 12
                    onClicked: root.closeRequested()
                }
            }
        }

        // Body: Sidebar izquierda + Área scrollable derecha
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0

            SettingsSidebar {
                theme: root.theme; controller: root.controller; activeSection: root.activeSection
                onSectionSelected: function(id) { root.activeSection = id }
            }

            Flickable {
                Layout.fillWidth: true; Layout.fillHeight: true
                contentWidth: width
                contentHeight: contentStack.implicitHeight + 48
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                Item {
                    id: contentStack
                    width: parent.width
                    implicitHeight: root.activeSection === "general" ? genTab.implicitHeight
                        : (root.activeSection === "appearance" ? appTab.implicitHeight : sysTab.implicitHeight)

                    SettingsGeneralTab {
                        id: genTab
                        visible: root.activeSection === "general"
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 24
                        theme: root.theme; resWidth: root.resWidth; resHeight: root.resHeight; fullscreen: root.fullscreen
                        serverConnect: root.serverConnect; closeBehavior: root.closeBehavior
                        onUpdateResWidth: function(v) { root.resWidth = v }
                        onUpdateResHeight: function(v) { root.resHeight = v }
                        onToggleFullscreen: root.fullscreen = !root.fullscreen
                        onUpdateServerConnect: function(v) { root.serverConnect = v }
                        onUpdateCloseBehavior: function(v) { root.closeBehavior = v }
                    }

                    SettingsAppearanceTab {
                        id: appTab
                        visible: root.activeSection === "appearance"
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 24
                        theme: root.theme; controller: root.controller
                        onThemeMutated: root.persistTheme()
                    }

                    SettingsSystemTabs {
                        id: sysTab
                        visible: root.activeSection !== "general" && root.activeSection !== "appearance"
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 24
                        theme: root.theme; controller: root.controller; section: root.activeSection
                        javaRuntimes: root.javaRuntimes; selectedJavaPath: root.selectedJavaPath; selectedJavaVendor: root.selectedJavaVendor
                        minRamMb: root.minRamMb; maxRamMb: root.maxRamMb; jvmArgs: root.jvmArgs
                        discordEnabled: root.discordEnabled; discordDetails: root.discordDetails; discordState: root.discordState
                        concurrentDownloads: root.concurrentDownloads
                        onUpdateJavaPath: function(p) { root.selectedJavaPath = p }
                        onUpdateVendor: function(v) { root.selectedJavaVendor = v }
                        onUpdateMinRam: function(mb) { root.minRamMb = mb }
                        onUpdateMaxRam: function(mb) { root.maxRamMb = mb }
                        onUpdateJvmArgs: function(a) { root.jvmArgs = a }
                        onToggleDiscord: root.discordEnabled = !root.discordEnabled
                        onUpdateDiscordDetails: function(d) { root.discordDetails = d }
                        onUpdateDiscordState: function(s) { root.discordState = s }
                        onUpdateConcurrent: function(n) { root.concurrentDownloads = n }
                    }
                }
            }
        }
    }
}
