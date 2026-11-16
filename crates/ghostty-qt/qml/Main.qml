import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import com.ghostty.launcher 1.0

ApplicationWindow {
    id: window
    width: 1280
    height: 800
    minimumWidth: 1024
    minimumHeight: 680
    visible: true
    title: "Ghostty Launcher"
    color: theme.bgVoid

    Theme {
        id: theme
    }

    LauncherController {
        id: controller
    }

    InstancesModel {
        id: instancesModel
    }

    property bool isIslandExpanded: false
    property string activeGroupTarget: ""
    property string contextModFilename: ""
    property string contextModUpdateVer: ""

    function switchTab(tabId) {
        controller.active_tab = tabId
        if (tabId === "instances") {
            window.isIslandExpanded = false
        } else {
            window.isIslandExpanded = true
        }
    }

    Component.onCompleted: {
        theme.loadFromJson(controller.theme_settings_json)
        controller.initialize()
    }

    Connections {
        target: controller
        function onInstances_revisionChanged() {
            instancesModel.reload()
            if (controller.last_created_instance_id.length > 0) {
                instancesModel.select_by_id(controller.last_created_instance_id)
            }
        }
    }

    Timer {
        interval: 50
        running: true
        repeat: true
        onTriggered: controller.poll_events()
    }

    // Keyboard Shortcuts
    Shortcut { sequence: "Escape"; onActivated: {
        if (contextMenu.isOpen) contextMenu.isOpen = false
        else if (confirmModal.isOpen) confirmModal.isOpen = false
        else if (logsModal.isOpen) logsModal.isOpen = false
        else if (instanceSettingsModal.isOpen) instanceSettingsModal.isOpen = false
        else if (createModal.isOpen) createModal.isOpen = false
        else if (accountModal.isOpen) accountModal.isOpen = false
        else if (window.isIslandExpanded) window.switchTab("instances")
    }}
    Shortcut { sequence: "Alt+1"; onActivated: window.switchTab("instances") }
    Shortcut { sequence: "Alt+2"; onActivated: window.switchTab("discover") }
    Shortcut { sequence: "Alt+3"; onActivated: window.switchTab("mods") }
    Shortcut { sequence: "Alt+4"; onActivated: window.switchTab("settings") }
    Shortcut { sequence: "Alt+N"; onActivated: createModal.isOpen = true }

    // LAYER 1 (z: 1): Global Minecraft Particles Canvas behind UI
    MinecraftParticlesCanvas {
        anchors.fill: parent
        z: 1
        theme: theme
        burstSeq: controller.burst_seq
        burstKind: controller.burst_kind
    }

    // LAYER 2 (z: 40): Top Dynamic Island Header
    DynamicIslandHeader {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        z: 40
        theme: theme
        controller: controller
        instancesModel: instancesModel
        currentTab: controller.active_tab
        isIslandExpanded: window.isIslandExpanded

        onTabSelected: function(tabId) {
            if (tabId === controller.active_tab && tabId !== "instances") {
                window.switchTab("instances")
            } else {
                window.switchTab(tabId)
            }
        }
        onCloseIsland: window.switchTab("instances")
        onOpenCreateInstance: createModal.isOpen = true
        onOpenAccountModal: accountModal.isOpen = true
        onOpenLogsModal: logsModal.isOpen = true
    }

    // LAYER 3 (z: 10): Base Main Content (InstancesView always rendered underneath)
    Item {
        id: mainBodyArea
        anchors.top: headerBar.bottom
        anchors.bottom: footerDock.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 4
        anchors.bottomMargin: 12
        z: 10

        InstancesView {
            id: instancesView
            anchors.fill: parent
            theme: theme
            controller: controller
            instancesModel: instancesModel
            opacity: window.isIslandExpanded ? 0.15 : 1.0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            onOpenCreateInstance: createModal.isOpen = true
            onOpenInstanceSettings: function(initialTab) {
                instanceSettingsModal.activeTab = initialTab || "general"
                instanceSettingsModal.isOpen = true
            }
            onOpenModsTab: window.switchTab("mods")
            onOpenDiscoverTab: window.switchTab("discover")
            onOpenLogsModal: logsModal.isOpen = true
            onRequestContextMenu: function(mx, my, kind, name, meta, fav, playing, extraGroup) {
                window.activeGroupTarget = extraGroup || ""
                var pt = instancesView.mapToItem(window.contentItem, mx, my)
                contextMenu.openAt(pt.x, pt.y, kind, name, meta, fav, playing)
            }
            onRequestDeleteInstance: function(instId, instName) {
                confirmModal.openConfirm(
                    "Eliminar Estancia",
                    "¿Estás seguro de eliminar permanentemente \"" + instName + "\" y todos sus archivos?",
                    "Eliminar",
                    true,
                    function() { controller.delete_instance_by_id(instId) }
                )
            }
        }

        // Expanded Dynamic Island Overlay Drawer (Discover / Mods / Settings)
        Item {
            anchors.fill: parent
            visible: window.isIslandExpanded && controller.active_tab !== "instances"
            z: 20

            DiscoverView {
                anchors.fill: parent
                visible: controller.active_tab === "discover"
                theme: theme
                controller: controller
                instancesModel: instancesModel
            }

            ModsManagerView {
                id: modsView
                anchors.fill: parent
                visible: controller.active_tab === "mods"
                theme: theme
                controller: controller
                instancesModel: instancesModel
                onOpenDiscoverTab: window.switchTab("discover")
                onRequestContentMenu: function(mx, my, fname, enabled, pinned, updVer) {
                    window.contextModFilename = fname
                    window.contextModUpdateVer = updVer || ""
                    contextMenu.isEnabledMod = enabled
                    contextMenu.isPinnedMod = pinned
                    contextMenu.updateVersion = updVer || ""
                    var pt = modsView.mapToItem(window.contentItem, mx, my)
                    contextMenu.openAt(pt.x, pt.y, "content", fname, modsView.kind.toUpperCase(), false, false)
                }
            }

            SettingsView {
                anchors.fill: parent
                visible: controller.active_tab === "settings"
                theme: theme
                controller: controller
                instancesModel: instancesModel
                onCloseRequested: window.switchTab("instances")
            }
        }
    }

    // LAYER 4 (z: 30): Bottom Status Footer Dock
    StatusFooterDock {
        id: footerDock
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        z: 30
        theme: theme
        controller: controller
        instancesModel: instancesModel
        onOpenLogsModal: logsModal.isOpen = true
        onOpenAccountModal: accountModal.isOpen = true
    }

    // LAYER 5 (z: 110..150): Modals, ContextMenu & Toasts
    AccountModal {
        id: accountModal
        theme: theme
        controller: controller
    }

    CreateInstanceModal {
        id: createModal
        theme: theme
        controller: controller
    }

    InstanceSettingsModal {
        id: instanceSettingsModal
        theme: theme
        controller: controller
        instancesModel: instancesModel
        onRequestDelete: function(instId, instName) {
            confirmModal.openConfirm(
                "Eliminar Estancia",
                "¿Estás seguro de eliminar permanentemente \"" + instName + "\" y todos sus archivos?",
                "Eliminar",
                true,
                function() { controller.delete_instance_by_id(instId) }
            )
        }
    }

    GameLogsModal {
        id: logsModal
        theme: theme
        controller: controller
        instancesModel: instancesModel
    }

    ConfirmModal {
        id: confirmModal
        theme: theme
    }

    ContextMenu {
        id: contextMenu
        theme: theme
        onActionTriggered: function(actionId) {
            if (actionId === "launch") controller.launch_instance(instancesModel.selected_id)
            else if (actionId === "stop") controller.stop_instance()
            else if (actionId === "new_instance") createModal.isOpen = true
            else if (actionId === "import_modpack") instancesView.triggerImportDialog()
            else if (actionId === "toggle_favorite") instancesModel.toggle_favorite_by_id(instancesModel.selected_id)
            else if (actionId === "assign_group") {
                confirmModal.openPrompt(
                    "Asignar a Grupo",
                    "Introduce el nombre del grupo para \"" + instancesModel.selected_name + "\":",
                    "ej. Modpacks, Técnico...",
                    instancesModel.selected_group,
                    "Guardar",
                    false,
                    function(val) { instancesModel.assign_group_by_id(instancesModel.selected_id, val) }
                )
            } else if (actionId === "rename_group") {
                var oldG = window.activeGroupTarget
                confirmModal.openPrompt(
                    "Renombrar Grupo",
                    "Nuevo nombre para el grupo \"" + oldG + "\":",
                    "Nuevo nombre...",
                    oldG,
                    "Renombrar",
                    false,
                    function(val) { instancesModel.rename_group_all(oldG, val) }
                )
            } else if (actionId === "delete_group") {
                instancesModel.delete_group_all(window.activeGroupTarget)
            } else if (actionId === "change_icon") {
                instanceSettingsModal.activeTab = "iconos"
                instanceSettingsModal.isOpen = true
            } else if (actionId === "duplicate") {
                controller.duplicate_instance_by_id(instancesModel.selected_id)
            } else if (actionId === "delete_instance") {
                confirmModal.openConfirm(
                    "Eliminar Estancia",
                    "¿Estás seguro de eliminar permanentemente \"" + instancesModel.selected_name + "\"?",
                    "Eliminar",
                    true,
                    function() { controller.delete_instance_by_id(instancesModel.selected_id) }
                )
            } else if (actionId === "open_mods") window.switchTab("mods")
            else if (actionId === "open_discover") window.switchTab("discover")
            else if (actionId === "instance_settings") {
                instanceSettingsModal.activeTab = "general"
                instanceSettingsModal.isOpen = true
            } else if (actionId === "open_folder") controller.open_instance_folder(instancesModel.selected_id)
            else if (actionId === "open_accounts") accountModal.isOpen = true
            else if (actionId === "open_logs") logsModal.isOpen = true
            else if (actionId === "cycle_theme") {
                theme.cyclePreset()
                controller.save_theme_settings_json(theme.toJson())
            } else if (actionId === "open_settings") window.switchTab("settings")
            else if (actionId === "mod_pin") controller.toggle_mod_pin(instancesModel.selected_id, window.contextModFilename, modsView.kind)
            else if (actionId === "mod_toggle") controller.toggle_instance_mod(instancesModel.selected_id, window.contextModFilename, modsView.kind)
            else if (actionId === "mod_delete") controller.delete_instance_mod(instancesModel.selected_id, window.contextModFilename, modsView.kind)
        }
    }

    ToastOverlay {
        anchors.right: parent.right
        anchors.bottom: footerDock.top
        anchors.rightMargin: 20
        anchors.bottomMargin: 14
        theme: theme
        controller: controller
    }
}
