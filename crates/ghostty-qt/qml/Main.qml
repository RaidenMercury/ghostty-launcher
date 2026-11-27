import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Effects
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
    font.family: theme.bodyFont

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
    property real islandCustomWidth: 960
    property real islandCustomHeight: 656
    property string activeGroupTarget: ""
    property string contextModFilename: ""
    property string contextModUpdateVer: ""

    readonly property real effectiveScale: Math.max(0.85, Math.min(1.25, theme ? theme.uiScale : 1.0))
    readonly property bool isExpandedIslandActive: window.isIslandExpanded && controller.active_tab !== "instances"
    readonly property bool isAnyModalOpen: accountModal.isOpen
        || createModal.isOpen
        || instanceSettingsModal.isOpen
        || logsModal.isOpen
        || confirmModal.isOpen
        || javaManagerModal.isOpen
        || modalFilePicker.isOpen
    readonly property bool hardwareBlurSupported: appSceneRoot.GraphicsInfo.api === GraphicsInfo.OpenGL
        || appSceneRoot.GraphicsInfo.api === GraphicsInfo.Vulkan
        || appSceneRoot.GraphicsInfo.api === GraphicsInfo.Metal
    // Do NOT include contextMenu.isOpen so right-click menus keep the background crisp without full-screen blur
    readonly property bool isAnyOverlayOpen: isExpandedIslandActive || isAnyModalOpen
    // Track actual modal fade opacity so background blur opens and closes 1:1 with the modal card
    readonly property real modalBlurFactor: Math.max(
        accountModal.opacity,
        createModal.opacity,
        instanceSettingsModal.opacity,
        logsModal.opacity,
        javaManagerModal.opacity,
        modalFilePicker.opacity,
        confirmModal.opacity
    )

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
        var capDir = controller.capture_dir()
        if (capDir && capDir.length > 0) {
            autoCaptureTimer.captureDirectory = capDir
            autoCaptureTimer.start()
        }
    }

    Timer {
        id: autoCaptureTimer
        property string captureDirectory: ""
        property int step: 0
        interval: 260
        repeat: true
        running: false
        onTriggered: {
            var dir = captureDirectory
            // Never mutate state in the same tick as grabToImage!
            if (step === 1) {
                window.switchTab("instances")
            } else if (step === 3) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/01_qt_instances.png") })
            } else if (step === 4) {
                window.switchTab("discover")
            } else if (step === 7) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/02_qt_discover.png") })
            } else if (step === 8) {
                window.switchTab("mods")
            } else if (step === 11) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/03_qt_mods.png") })
            } else if (step === 12) {
                window.switchTab("settings")
                settingsView.activeSection = "general"
            } else if (step === 14) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/04_qt_settings_0.png") })
            } else if (step === 15) {
                settingsView.activeSection = "java"
            } else if (step === 17) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/04_qt_settings_1.png") })
            } else if (step === 18) {
                settingsView.activeSection = "memory"
            } else if (step === 20) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/04_qt_settings_2.png") })
            } else if (step === 21) {
                settingsView.activeSection = "discord"
            } else if (step === 23) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/04_qt_settings_3.png") })
            } else if (step === 24) {
                settingsView.activeSection = "appearance"
            } else if (step === 26) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/04_qt_settings_4.png") })
            } else if (step === 27) {
                settingsView.activeSection = "advanced"
            } else if (step === 29) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/04_qt_settings_5.png") })
            } else if (step === 30) {
                window.switchTab("instances")
                createModal.isOpen = true
            } else if (step === 32) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/05_qt_create_modal.png") })
            } else if (step === 33) {
                createModal.isOpen = false
                accountModal.isOpen = true
            } else if (step === 35) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/06_qt_account_modal.png") })
            } else if (step === 36) {
                accountModal.isOpen = false
                instanceSettingsModal.activeTab = "general"
                instanceSettingsModal.isOpen = true
            } else if (step === 38) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/07_qt_instance_settings.png") })
            } else if (step === 39) {
                instanceSettingsModal.activeTab = "display"
            } else if (step === 41) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/07b_qt_instance_settings_display.png") })
            } else if (step === 42) {
                instanceSettingsModal.isOpen = false
                javaManagerModal.isOpen = true
            } else if (step === 45) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/12_qt_java_manager.png") })
            } else if (step === 46) {
                javaManagerModal.isOpen = false
                logsModal.isOpen = true
            } else if (step === 48) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/08_qt_logs_modal.png") })
            } else if (step === 49) {
                logsModal.isOpen = false
                contextMenu.openAt(180, 210, "instance", instancesModel.selected_name, instancesModel.selected_loader.toUpperCase() + " · " + instancesModel.selected_version, instancesModel.selected_favorite, false)
            } else if (step === 51) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/09_qt_context_menu.png") })
            } else if (step === 52) {
                contextMenu.isOpen = false
                window.switchTab("instances")
                theme.uiScale = 1.15
            } else if (step === 55) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/10_qt_scale115.png") })
            } else if (step === 56) {
                headerBar.debugForcePlaying = true
            } else if (step === 58) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/11_qt_playing_115.png") })
            } else if (step === 59) {
                headerBar.debugForcePlaying = false
                theme.uiScale = 1.0
                confirmModal.openConfirm(
                    theme.trFmt("horizon_jdk_req_title", 25),
                    theme.trFmt("horizon_jdk_req_body", "Horizon necesita Java JDK 25 (con javac) para preparar Minecraft 26.3.", 25),
                    theme.trFmt("horizon_jdk_req_btn", 25),
                    false,
                    null
                )
            } else if (step === 61) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/13_qt_confirm_modal.png") })
            } else if (step === 62) {
                confirmModal.isOpen = false
                theme.language = "en"
                window.switchTab("instances")
            } else if (step === 65) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/14_qt_english_instances.png") })
            } else if (step === 66) {
                window.switchTab("settings")
            } else if (step === 69) {
                windowBg.grabToImage(function(res) { res.saveToFile(dir + "/15_qt_english_settings.png") })
            } else if (step >= 71) {
                controller.exit_app(0)
            }
            step = step + 1
        }
    }

    Connections {
        target: controller
        function onInstances_revisionChanged() {
            instancesModel.reload()
            if (controller.last_created_instance_id.length > 0) {
                instancesModel.select_by_id(controller.last_created_instance_id)
            }
        }
        function onHorizon_java_required_seqChanged() {
            var reqMajor = controller.horizon_java_required_major || 25
            var reqInstId = controller.horizon_java_required_instance_id
            confirmModal.openConfirm(
                theme.trFmt("horizon_jdk_req_title", reqMajor),
                theme.trFmt("horizon_jdk_req_body", controller.horizon_java_required_message, reqMajor),
                theme.trFmt("horizon_jdk_req_btn", reqMajor),
                false,
                function() {
                    window.switchTab("instances")
                    controller.show_toast(
                        "info",
                        theme.trFmt("horizon_jdk_toast_title", reqMajor),
                        theme.tr("horizon_jdk_toast_msg")
                    )
                    controller.prepare_horizon_for_instance(reqInstId || "", true)
                }
            )
        }
    }

    Timer {
        interval: (controller.playing_instance_id.length > 0
            || controller.is_launching
            || controller.is_busy_account
            || controller.is_searching_discover
            || controller.is_auditing_mods
            || controller.is_checking_updates
            || controller.is_downloading_java
            || controller.is_preparing_horizon
            || controller.is_analyzing_crash) ? 50 : 350
        running: true
        repeat: true
        onTriggered: controller.poll_events()
    }

    // Keyboard Shortcuts
    Shortcut { sequence: "Escape"; onActivated: {
        if (contextMenu.isOpen) contextMenu.isOpen = false
        else if (modalFilePicker.isOpen) modalFilePicker.isOpen = false
        else if (confirmModal.isOpen) confirmModal.isOpen = false
        else if (logsModal.isOpen) logsModal.isOpen = false
        else if (javaManagerModal.isOpen) javaManagerModal.isOpen = false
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

    Rectangle {
        id: windowBg
        anchors.fill: parent
        clip: true
        color: theme.bgVoid

        // LAYER 1 (z: 1): Flujo continuo en reposo en el fondo (1:1 nativo)
        MinecraftParticlesCanvas {
            id: particlesCanvas
            anchors.fill: parent
            z: 1
            renderRole: "ambient"
            theme: theme
            paused: window.isAnyOverlayOpen || !window.active
        }

        // LAYER 2..5 Scaled UI Root (supports 90% / 100% / 108% / 115% seamlessly with no parent clip)
        Item {
            id: rootViewport
            width: parent.width / window.effectiveScale
            height: parent.height / window.effectiveScale
            scale: window.effectiveScale
            transformOrigin: Item.TopLeft
            z: 5

    // Escena completa 1:1 (Header + Main + Footer): sincronizada frame-a-frame con modalBlurFactor
    Item {
        id: appSceneRoot
        anchors.fill: parent
        z: 10
        opacity: (window.modalBlurFactor > 0.01 && (!window.hardwareBlurSupported || theme.backdropMode === "translucent"))
            ? (1.0 - window.modalBlurFactor * 0.64)
            : 1.0
        layer.enabled: window.modalBlurFactor > 0.01 && window.hardwareBlurSupported && theme && theme.backdropMode !== "translucent"
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 20
            blur: window.modalBlurFactor * 0.54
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
        onOpenLogsModal: function(instId) {
            logsModal.targetInstanceId = (instId && instId.length > 0) ? instId : (instancesModel ? instancesModel.selected_id : "")
            logsModal.isOpen = true
        }
        onMascotClicked: burstParticles.burst("mascot")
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
            enabled: !window.isAnyOverlayOpen
            heroPaused: window.isAnyOverlayOpen || !window.active
            theme: theme
            controller: controller
            instancesModel: instancesModel

            opacity: (islandScrim.visible && window.modalBlurFactor <= 0.01 && (!window.hardwareBlurSupported || theme.backdropMode === "translucent"))
                ? (1.0 - islandScrim.opacity * 0.66)
                : 1.0

            layer.enabled: islandScrim.visible && window.modalBlurFactor <= 0.01 && window.hardwareBlurSupported && theme && theme.backdropMode !== "translucent"
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 20
                blur: islandScrim.opacity * 0.56
            }

            onOpenCreateInstance: createModal.isOpen = true
            onOpenInstanceSettings: function(initialTab) {
                instanceSettingsModal.activeTab = initialTab || "general"
                instanceSettingsModal.isOpen = true
            }
            onOpenModsTab: window.switchTab("mods")
            onOpenDiscoverTab: window.switchTab("discover")
            onOpenLogsModal: function(instId) {
                logsModal.targetInstanceId = (instId && instId.length > 0) ? instId : (instancesModel ? instancesModel.selected_id : "")
                logsModal.isOpen = true
            }
            onHeroPlayBoom: function(mx, my) {
                var pt = instancesView.mapToItem(windowBg, mx, my)
                burstParticles.burstAt("launch", pt.x, pt.y)
            }
            onRequestContextMenu: function(mx, my, kind, name, meta, fav, playing, extraGroup) {
                window.activeGroupTarget = extraGroup || ""
                var pt = instancesView.mapToItem(rootViewport, mx, my)
                contextMenu.openAt(pt.x, pt.y, kind, name, meta, fav, playing)
            }
            onRequestDeleteInstance: function(instId, instName) {
                confirmModal.openConfirm(
                    theme.tr("delete_instance_title"),
                    theme.trFmt("delete_instance_confirm", instName),
                    theme.tr("delete_label"),
                    true,
                    function() { controller.delete_instance_by_id(instId) }
                )
            }
        }

        // Expanded Dynamic Island Floating Overlay Window (Discover / Mods / Settings)
        Rectangle {
            id: islandScrim
            anchors.fill: parent
            anchors.leftMargin: -24
            anchors.rightMargin: -24
            anchors.topMargin: -4
            anchors.bottomMargin: -12
            visible: opacity > 0.01
            opacity: window.isExpandedIslandActive ? 1.0 : 0.0
            color: "#8805070c"
            z: 20

            Behavior on opacity {
                NumberAnimation { duration: theme.durFast; easing.type: Easing.BezierSpline; easing.bezierCurve: theme.easeOut }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: window.switchTab("instances")
            }

            Item {
                id: floatingIslandBox
                width: Math.min(parent.width - 36, Math.max(660, window.islandCustomWidth))
                height: Math.min(parent.height - 18, Math.max(460, window.islandCustomHeight))
                x: Math.round((parent.width - width) / 2)
                y: window.isExpandedIslandActive ? 8 : -8
                transformOrigin: Item.Top
                scale: window.isExpandedIslandActive ? 1.0 : 0.955

                // Sombra acoplada directamente a floatingIslandBox + base sólida para que jamás exista agujero transparente
                SoftGlow {
                    anchors.fill: parent
                    z: -2
                    shadowOnly: true
                    radius: 14
                    shadowBlur: 0.78
                    shadowColor: "#d6000000"
                    shadowOffsetY: 12
                }

                Rectangle {
                    anchors.fill: parent
                    z: -1
                    radius: 14
                    color: theme.bgSurface
                    border.width: 1
                    border.color: theme.borderStrong
                }

                Behavior on scale {
                    NumberAnimation { duration: theme.durDrawer; easing.type: Easing.BezierSpline; easing.bezierCurve: theme.easeDrawer }
                }
                Behavior on y {
                    NumberAnimation { duration: theme.durDrawer; easing.type: Easing.BezierSpline; easing.bezierCurve: theme.easeDrawer }
                }
                Behavior on width {
                    enabled: !islandRightResize.pressed && !islandCornerResize.pressed
                    SpringAnimation { spring: theme.islandSpring; damping: 0.62; epsilon: 0.5 }
                }
                Behavior on height {
                    enabled: !islandBottomResize.pressed && !islandCornerResize.pressed
                    SpringAnimation { spring: theme.islandSpring; damping: 0.62; epsilon: 0.5 }
                }

                MouseArea { anchors.fill: parent }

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
                        var pt = modsView.mapToItem(rootViewport, mx, my)
                        contextMenu.openAt(pt.x, pt.y, "content", fname, modsView.kind.toUpperCase(), false, false)
                    }
                }

                SettingsView {
                    id: settingsView
                    anchors.fill: parent
                    visible: controller.active_tab === "settings"
                    theme: theme
                    controller: controller
                    instancesModel: instancesModel
                    onCloseRequested: window.switchTab("instances")
                    onOpenJavaManagerRequested: javaManagerModal.isOpen = true
                    onBrowseJavaRequested: {
                        modalFilePicker.pickerMode = "java_bin"
                        modalFilePicker.initialKind = "java_bin"
                        modalFilePicker.extensionsCsv = ""
                        modalFilePicker.title = theme.tr("java_picker_title")
                        modalFilePicker.subtitle = theme.tr("java_picker_sub")
                        modalFilePicker.acceptLabel = theme.tr("java_picker_accept")
                        modalFilePicker.isOpen = true
                    }
                }

                // Interactive Resize Handles (Right, Bottom, Bottom-Right Corner)
                MouseArea {
                    id: islandRightResize
                    width: 8
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 16
                    cursorShape: Qt.SizeHorCursor
                    property real startX: 0
                    property real startW: 0
                    onPressed: function(mouse) {
                        startX = mapToItem(islandScrim, mouse.x, mouse.y).x
                        startW = floatingIslandBox.width
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var curX = mapToItem(islandScrim, mouse.x, mouse.y).x
                        window.islandCustomWidth = Math.max(760, Math.min(islandScrim.width - 48, startW + (curX - startX) * 2))
                    }
                }

                MouseArea {
                    id: islandBottomResize
                    height: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 16
                    cursorShape: Qt.SizeVerCursor
                    property real startY: 0
                    property real startH: 0
                    onPressed: function(mouse) {
                        startY = mapToItem(islandScrim, mouse.x, mouse.y).y
                        startH = floatingIslandBox.height
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var curY = mapToItem(islandScrim, mouse.x, mouse.y).y
                        window.islandCustomHeight = Math.max(480, Math.min(islandScrim.height - 20, startH + (curY - startY)))
                    }
                }

                MouseArea {
                    id: islandCornerResize
                    width: 16
                    height: 16
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    cursorShape: Qt.SizeFDiagCursor
                    property real startX: 0
                    property real startY: 0
                    property real startW: 0
                    property real startH: 0
                    onPressed: function(mouse) {
                        var pt = mapToItem(islandScrim, mouse.x, mouse.y)
                        startX = pt.x
                        startY = pt.y
                        startW = floatingIslandBox.width
                        startH = floatingIslandBox.height
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var pt = mapToItem(islandScrim, mouse.x, mouse.y)
                        window.islandCustomWidth = Math.max(760, Math.min(islandScrim.width - 48, startW + (pt.x - startX) * 2))
                        window.islandCustomHeight = Math.max(480, Math.min(islandScrim.height - 20, startH + (pt.y - startY)))
                    }
                }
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
        onOpenLogsModal: function(instId) {
            logsModal.targetInstanceId = (instId && instId.length > 0) ? instId : (instancesModel ? instancesModel.selected_id : "")
            logsModal.isOpen = true
        }
        onOpenAccountModal: accountModal.isOpen = true
    }
    } // appSceneRoot

    // LAYER 5 (z: 110..150): Modals, ContextMenu & Toasts
    AccountModal {
        id: accountModal
        theme: theme
        controller: controller
        blurSource: mainBodyArea
        onRequestSkinPicker: {
            modalFilePicker.pickerMode = "skin"
            modalFilePicker.initialKind = "skin"
            modalFilePicker.extensionsCsv = "png"
            modalFilePicker.title = theme.tr("skin_picker_title")
            modalFilePicker.subtitle = theme.tr("skin_picker_sub")
            modalFilePicker.acceptLabel = theme.tr("skin_picker_accept")
            modalFilePicker.isOpen = true
        }
    }

    CreateInstanceModal {
        id: createModal
        theme: theme
        controller: controller
        blurSource: mainBodyArea
    }

    InstanceSettingsModal {
        id: instanceSettingsModal
        theme: theme
        controller: controller
        instancesModel: instancesModel
        blurSource: mainBodyArea
        onRequestIconPicker: {
            modalFilePicker.pickerMode = "icon"
            modalFilePicker.initialKind = "icon"
            modalFilePicker.extensionsCsv = "png,jpg,jpeg,webp"
            modalFilePicker.title = theme.tr("icon_picker_title")
            modalFilePicker.subtitle = theme.tr("icon_picker_sub")
            modalFilePicker.acceptLabel = theme.tr("icon_picker_accept")
            modalFilePicker.isOpen = true
        }
        onRequestDelete: function(instId, instName) {
            confirmModal.openConfirm(
                theme.tr("delete_instance_title"),
                theme.trFmt("delete_instance_confirm", instName),
                theme.tr("delete_label"),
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
        blurSource: mainBodyArea
    }

    JavaManagerModal {
        id: javaManagerModal
        theme: theme
        controller: controller
        blurSource: mainBodyArea
    }

    FilePickerModal {
        id: modalFilePicker
        property string pickerMode: ""
        theme: theme
        controller: controller
        blurSource: mainBodyArea
        z: 140
        onFileSelected: function(filePath) {
            if (pickerMode === "skin") {
                if (controller && controller.active_account_id.length > 0) {
                    controller.upload_local_skin_file(controller.active_account_id, filePath, controller.active_account_model)
                }
            } else if (pickerMode === "icon") {
                if (controller) {
                    var d = controller.read_local_image_data_url(filePath)
                    if (d && d.length > 0) instanceSettingsModal.editIcon = d
                }
            } else if (pickerMode === "java_bin") {
                settingsView.selectedJavaPath = filePath
            }
        }
    }

    ConfirmModal {
        id: confirmModal
        theme: theme
        blurSource: mainBodyArea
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
                    theme.tr("assign_group_title"),
                    theme.trFmt("assign_group_desc", instancesModel.selected_name),
                    theme.tr("assign_group_ph"),
                    instancesModel.selected_group,
                    theme.tr("save_btn"),
                    false,
                    function(val) { instancesModel.assign_group_by_id(instancesModel.selected_id, val) }
                )
            } else if (actionId === "rename_group") {
                var oldG = window.activeGroupTarget
                confirmModal.openPrompt(
                    theme.tr("rename_group_title"),
                    theme.trFmt("rename_group_desc", oldG),
                    theme.tr("rename_group_ph"),
                    oldG,
                    theme.tr("rename_group_btn"),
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
                    theme.tr("delete_instance_title"),
                    theme.trFmt("delete_instance_confirm", instancesModel.selected_name),
                    theme.tr("delete_label"),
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
            else if (actionId === "open_logs") {
                logsModal.targetInstanceId = instancesModel ? instancesModel.selected_id : ""
                logsModal.isOpen = true
            }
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
            anchors.bottom: parent.bottom
            anchors.rightMargin: 20
            anchors.bottomMargin: footerDock.height + 14
            theme: theme
            controller: controller
        }
    }

    // LAYER TOP (z: 200): Explosiones radiales en primer plano sobre tarjetas, modales e isla (click-through)
    MinecraftParticlesCanvas {
        id: burstParticles
        anchors.fill: parent
        z: 200
        enabled: false
        renderRole: "burst"
        theme: theme
        burstSeq: controller.burst_seq
        burstKind: controller.burst_kind
        paused: !window.active
    }
    }
}
