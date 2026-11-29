pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "atoms"

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel
    property string currentTab: "instances"
    property string currentSubKind: "mods"
    property bool manageExpanded: true
    property string mascotMood: "idle"
    property int sessionSeconds: 0
    property bool accountMenuOpen: false
    property bool debugForcePlaying: false

    signal tabSelected(string tabId)
    signal subKindSelected(string kind)
    signal openCreateInstance()
    signal openAccountModal()
    signal openLogsModal(string instanceId)
    signal mascotClicked()

    width: 214
    color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.96) : "#f512151b"

    readonly property bool isPlaying: debugForcePlaying || (root.controller && root.controller.playing_instance_id.length > 0)
    readonly property bool isDownloading: !debugForcePlaying && root.controller && (root.controller.is_launching || root.controller.is_preparing_horizon || root.controller.is_downloading_java)
    readonly property bool hasLiveActivity: debugForcePlaying || isPlaying || isDownloading
    readonly property string activeRuntimeId: {
        if (!root.controller) return ""
        if (root.controller.playing_instance_id.length > 0) return root.controller.playing_instance_id
        if (root.controller.launching_instance_id.length > 0) return root.controller.launching_instance_id
        return ""
    }
    readonly property var activeRuntimeInstance: {
        var targetId = root.activeRuntimeId
        if (!targetId || !root.instancesModel || !root.instancesModel.all_instances_json) return null
        try {
            var arr = JSON.parse(root.instancesModel.all_instances_json)
            for (var i = 0; i < arr.length; i++) {
                if (arr[i] && arr[i].id === targetId) return arr[i]
            }
        } catch (e) {}
        return null
    }
    readonly property var accountsList: {
        try { return JSON.parse(root.controller ? root.controller.accounts_json : "[]") }
        catch (e) { return [] }
    }
    readonly property string activeAccountSkin: root.controller ? root.controller.active_account_skin : ""

    Timer {
        interval: 1000
        running: root.isPlaying
        repeat: true
        onRunningChanged: if (running) root.sessionSeconds = 0
        onTriggered: root.sessionSeconds += 1
    }

    function formatElapsed(sec) {
        var mins = Math.floor(sec / 60)
        var rem = sec % 60
        return (mins < 10 ? "0" : "") + mins + ":" + (rem < 10 ? "0" : "") + rem
    }

    // Borde derecho hairline
    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 1
        color: root.theme ? root.theme.borderHairline : "#0fffffff"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14

        // Brand Header
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 10

            GhosttyMascot {
                theme: root.theme
                mood: root.mascotMood
                size: "sm"
                showFrame: false
                bubblePosition: "bottom"
                onMascotTapped: root.mascotClicked()
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: "GHOSTTY"
                    color: root.theme ? root.theme.textPrimary : "#f4f6f9"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.4
                }
                Text {
                    text: "CLIENT"
                    color: root.theme ? root.theme.accent : "#10b981"
                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                    font.pixelSize: 9
                    font.weight: Font.Medium
                    font.letterSpacing: 1.8
                }
            }
        }

        // Primary Action: + Nueva Instancia
        GhostButton {
            Layout.fillWidth: true
            theme: root.theme
            variant: "accent_subtle"
            buttonHeight: 36
            cornerRadius: 10
            iconName: "plus"
            pixelSize: 12
            text: root.theme ? root.theme.tr("new_instance") : "Nueva Instancia"
            onClicked: root.openCreateInstance()
        }

        // Navigation Items
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: [
                    { id: "instances", icon: "gamepad",  label: root.theme ? root.theme.tr("nav_instances") : "Estancias", shortcut: "1" },
                    { id: "discover",  icon: "compass",  label: root.theme ? root.theme.tr("nav_discover") : "Explorar",   shortcut: "2" },
                    { id: "mods",      icon: "layers",   label: root.theme ? root.theme.tr("nav_mods") : "Administrar",    shortcut: "3" },
                    { id: "settings",  icon: "settings", label: root.theme ? root.theme.tr("nav_settings") : "Ajustes",    shortcut: "4" }
                ]

                delegate: ColumnLayout {
                    id: navGroup
                    required property var modelData
                    readonly property bool isSelected: root.currentTab === modelData.id
                    readonly property bool isManageItem: modelData.id === "mods"

                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle {
                        id: navRow
                        readonly property bool isSelected: navGroup.isSelected

                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 10
                        color: isSelected
                            ? (root.theme ? root.theme.accentSoft : "#2210b981")
                            : (navArea.containsMouse ? (root.theme ? root.theme.controlBg : "#0affffff") : "transparent")
                        border.width: 1
                        border.color: isSelected
                            ? (root.theme ? root.theme.accentBorder : "#4410b981")
                            : "transparent"

                        scale: navArea.pressed ? 0.975 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                        }
                        Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                        // Left active indicator pill
                        Rectangle {
                            visible: navRow.isSelected
                            width: 3
                            height: 18
                            radius: 1.5
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.theme ? root.theme.accent : "#10b981"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 13
                            anchors.rightMargin: 10
                            spacing: 10

                            Icon {
                                width: 16; height: 16
                                name: navGroup.modelData.icon
                                color: navRow.isSelected
                                    ? (root.theme ? root.theme.accent : "#10b981")
                                    : (navArea.containsMouse ? "#f4f6f9" : "#9ca3af")
                            }

                            Text {
                                Layout.fillWidth: true
                                text: navGroup.modelData.label
                                color: navRow.isSelected ? "#ffffff" : (navArea.containsMouse ? "#e2e7ef" : "#9ca3af")
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 13
                                font.weight: navRow.isSelected ? Font.Medium : Font.Normal
                                elide: Text.ElideRight
                            }

                            Icon {
                                visible: navGroup.isManageItem
                                width: 12; height: 12
                                name: root.manageExpanded ? "chevron-down" : "chevron-right"
                                color: navRow.isSelected ? (root.theme ? root.theme.accent : "#10b981") : "#6b7280"
                            }

                            Text {
                                visible: !navGroup.isManageItem && navArea.containsMouse && !navRow.isSelected
                                text: "⌥" + navGroup.modelData.shortcut
                                color: "#6b7280"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: navArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (navGroup.isManageItem) {
                                    if (root.currentTab === "mods") {
                                        root.manageExpanded = !root.manageExpanded
                                    } else {
                                        root.manageExpanded = true
                                        root.tabSelected("mods")
                                    }
                                } else {
                                    root.tabSelected(navGroup.modelData.id)
                                }
                            }
                        }
                    }

                    // 1-level collapsible sub-tabs under "Administrar"
                    ColumnLayout {
                        visible: navGroup.isManageItem && root.manageExpanded
                        Layout.fillWidth: true
                        Layout.leftMargin: 18
                        spacing: 2

                        Repeater {
                            model: [
                                { id: "mods",          icon: "package",  label: root.theme ? root.theme.tr("sub_mods") : "Mods", visible: true },
                                { id: "resourcepacks", icon: "palette",  label: root.theme ? root.theme.tr("sub_resourcepacks") : "Texturas", visible: true },
                                { id: "shaderpacks",   icon: "sparkles", label: root.theme ? root.theme.tr("sub_shaders") : "Shaders", visible: true },
                                { id: "worlds",        icon: "folder",   label: root.theme ? root.theme.tr("sub_worlds") : "Mundos", visible: true },
                                { id: "screenshots",   icon: "image",    label: root.theme ? root.theme.tr("sub_screenshots") : "Capturas", visible: true },
                                { id: "schematics",    icon: "layers",   label: root.theme ? root.theme.tr("sub_schematics") : "Schematics", visible: !!(root.controller && root.controller.has_schematics_support) }
                            ]

                            delegate: Rectangle {
                                id: subRow
                                required property var modelData
                                readonly property bool isSubSelected: root.currentTab === "mods" && root.currentSubKind === modelData.id

                                visible: !!modelData.visible
                                Layout.fillWidth: true
                                Layout.preferredHeight: visible ? 30 : 0
                                radius: 8
                                color: isSubSelected
                                    ? (root.theme ? root.theme.rgba(root.theme.accent, 0.14) : "#2210b981")
                                    : (subArea.containsMouse ? (root.theme ? root.theme.controlBg : "#0affffff") : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Icon {
                                        width: 13; height: 13
                                        name: subRow.modelData.icon
                                        color: subRow.isSubSelected
                                            ? (root.theme ? root.theme.accent : "#10b981")
                                            : (subArea.containsMouse ? "#e2e7ef" : "#7c8594")
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: subRow.modelData.label
                                        color: subRow.isSubSelected ? "#ffffff" : (subArea.containsMouse ? "#e2e7ef" : "#9ca3af")
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 12
                                        font.weight: subRow.isSubSelected ? Font.Medium : Font.Normal
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: subArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.subKindSelected(subRow.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Live Session / Download Activity Card
        Rectangle {
            visible: root.hasLiveActivity
            Layout.fillWidth: true
            Layout.preferredHeight: liveCol.implicitHeight + 18
            radius: 11
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.isPlaying
                ? (root.theme ? root.theme.accentBorder : "#5510b981")
                : (root.theme ? root.theme.borderSubtle : "#14ffffff")

            ColumnLayout {
                id: liveCol
                anchors.fill: parent
                anchors.margins: 9
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Rectangle {
                        width: 7; height: 7; radius: 3.5
                        color: root.isPlaying ? "#10b981" : (root.theme ? root.theme.accent : "#10b981")
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.isPlaying
                            ? (root.activeRuntimeInstance ? root.activeRuntimeInstance.name : (root.theme ? root.theme.tr("session_running") : "En partida"))
                            : (root.controller ? root.controller.launch_status : "")
                        color: "#f4f6f9"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                }

                // Progress bar for downloading/launching
                Rectangle {
                    visible: root.isDownloading
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: "#18ffffff"
                    Rectangle {
                        width: parent.width * Math.max(0.05, Math.min(1.0, (root.controller ? root.controller.launch_progress : 0) / 100.0))
                        height: parent.height
                        radius: 2
                        color: root.theme ? root.theme.accent : "#10b981"
                    }
                }

                RowLayout {
                    visible: root.isPlaying
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: root.formatElapsed(root.sessionSeconds)
                        color: root.theme ? root.theme.accent : "#10b981"
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.features: root.theme ? root.theme.tnumFeatures : ({})
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                    GhostButton {
                        theme: root.theme
                        compact: true
                        buttonHeight: 24
                        cornerRadius: 6
                        iconName: "terminal"
                        onClicked: root.openLogsModal(root.activeRuntimeId)
                    }
                    GhostButton {
                        theme: root.theme
                        variant: "danger"
                        compact: true
                        buttonHeight: 24
                        cornerRadius: 6
                        iconName: "square"
                        iconFilled: true
                        onClicked: if (root.controller) root.controller.stop_instance()
                    }
                }
            }
        }

        // Account Profile Footer Card
        Rectangle {
            id: accountFooter
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            radius: 12
            color: accArea.containsMouse
                ? (root.theme ? root.theme.bgElevated : "#1d222c")
                : (root.theme ? root.theme.bgCard : "#171b23")
            border.width: 1
            border.color: root.accountMenuOpen
                ? (root.theme ? root.theme.accent : "#10b981")
                : (accArea.containsMouse ? (root.theme ? root.theme.accentBorder : "#4410b981") : (root.theme ? root.theme.borderSubtle : "#14ffffff"))

            scale: accArea.pressed ? 0.975 : 1.0
            Behavior on scale {
                NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
            }
            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                PlayerHead {
                    width: 30; height: 30
                    username: root.accountsList.length > 0 && root.controller ? root.controller.active_account_name : ""
                    skinUrl: root.accountsList.length > 0 ? root.activeAccountSkin : ""
                    theme: root.theme
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: root.accountsList.length > 0 && root.controller
                            ? root.controller.active_account_name
                            : (root.theme ? root.theme.tr("acc_setup_needed") : "Sin cuenta")
                        color: root.accountsList.length > 0 ? "#f4f6f9" : "#d1d5db"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.accountsList.length > 0 && root.controller
                            ? root.controller.active_account_type
                            : (root.theme ? root.theme.tr("acc_setup_sub") : "Añadir cuenta")
                        color: (root.accountsList.length > 0 && root.controller && root.controller.active_account_type === "Microsoft")
                            ? (root.theme ? root.theme.accent : "#10b981")
                            : "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Icon {
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    name: "chevron-down"
                    color: "#9ca3af"
                }
            }

            MouseArea {
                id: accArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.accountMenuOpen = !root.accountMenuOpen
            }

            MouseArea {
                visible: root.accountMenuOpen
                x: -14; y: -600
                width: 2400; height: 1600
                z: 49
                onClicked: root.accountMenuOpen = false
            }

            AccountQuickPopover {
                theme: root.theme
                controller: root.controller
                isOpen: root.accountMenuOpen
                accountsList: root.accountsList
                x: 0
                y: -height - 8
                z: 50
                onCloseRequested: root.accountMenuOpen = false
                onOpenAccountsModal: root.openAccountModal()
            }
        }
    }
}
