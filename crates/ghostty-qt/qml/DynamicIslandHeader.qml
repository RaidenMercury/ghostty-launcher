import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property var controller
    property var instancesModel
    property string currentTab: "instances"
    property bool isIslandExpanded: false
    property int sessionSeconds: 0

    signal tabSelected(string tabId)
    signal closeIsland()
    signal openCreateInstance()
    signal openAccountModal()
    signal openLogsModal()

    height: 76

    property string hoveredTabLabel: ""
    property real hoveredTabCenterX: 0
    property bool accountMenuOpen: false

    readonly property var accountsList: {
        try {
            return JSON.parse(controller ? controller.accounts_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var navTabs: [
        { id: "instances", label: root.theme ? root.theme.tr("nav_instances") : "Estancias", icon: "gamepad" },
        { id: "discover",  label: root.theme ? root.theme.tr("nav_discover")  : "Explorar",  icon: "compass" },
        { id: "mods",      label: root.theme ? root.theme.tr("nav_mods")      : "Contenido", icon: "package" },
        { id: "settings",  label: root.theme ? root.theme.tr("nav_settings")  : "Ajustes",   icon: "settings" }
    ]

    function formatElapsed(sec) {
        var m = Math.floor(sec / 60)
        var s = sec % 60
        return (m < 10 ? "0" + m : "" + m) + ":" + (s < 10 ? "0" + s : "" + s)
    }

    Timer {
        interval: 1000
        running: root.controller ? (root.controller.playing_instance_id.length > 0) : false
        repeat: true
        onRunningChanged: if (running) root.sessionSeconds = 0
        onTriggered: root.sessionSeconds += 1
    }

    readonly property bool hasLiveActivity: root.controller && (root.controller.is_launching || root.controller.playing_instance_id.length > 0)
    readonly property bool compactBrand: root.width < 1120 && (root.hasLiveActivity || root.isIslandExpanded)
    readonly property bool showNewInstLabel: root.width >= (root.hasLiveActivity ? 1060 : 960)

    // Top Header Bar: structured 3-zone RowLayout so Dynamic Island NEVER overlaps Left Brand or Right Actions
    RowLayout {
        id: headerLayout
        anchors.fill: parent
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        spacing: 12

        // Left: Ghostty Mascot + GHOSTTY LAUNCHER
        Row {
            id: leftBrand
            Layout.alignment: Qt.AlignVCenter
            spacing: 10

            Item {
                width: 40
                height: 40
                anchors.verticalCenter: parent.verticalCenter

                // Soft bloom halo behind mascot when active/launching
                Rectangle {
                    anchors.centerIn: parent
                    width: 48
                    height: 48
                    radius: 24
                    color: root.theme ? root.theme.rgba(root.theme.accent, root.hasLiveActivity ? 0.24 : 0.10) : "#1a10b981"
                    Behavior on color { ColorAnimation { duration: 220 } }
                }

                GhosttyMascot {
                    anchors.centerIn: parent
                    theme: root.theme
                    size: "sm"
                    showFrame: false
                    mood: (root.controller && root.controller.is_launching) ? "launching" :
                          ((root.controller && (root.controller.is_searching_discover || root.controller.is_downloading_java || root.controller.is_auditing_mods || root.controller.is_preparing_horizon)) ? "loading" :
                          ((root.controller && root.controller.playing_instance_id.length > 0) ? "happy" : "idle"))
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Text {
                    text: "GHOSTTY"
                    color: root.theme ? root.theme.textPrimary : "#f3f4f6"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: root.width < 1100 ? 17 : 20
                    font.bold: true
                    font.letterSpacing: 0.8
                }
                Text {
                    visible: !root.compactBrand
                    text: "LAUNCHER"
                    color: root.theme ? root.theme.accent : "#10b981"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: root.width < 1100 ? 17 : 20
                    font.bold: true
                    font.letterSpacing: 0.8
                }
            }
        }

        // Balance spacer left
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: 4
        }

        // Center: Floating Dynamic Island + Bloom wrapper
        Item {
            id: islandWrapper
            Layout.alignment: Qt.AlignVCenter
            readonly property real maxAvailableWidth: Math.max(224, headerLayout.width - leftBrand.implicitWidth - rightActions.implicitWidth - 36)
            readonly property real desiredWidth: islandRow.implicitWidth + 24
            Layout.preferredWidth: Math.min(maxAvailableWidth, desiredWidth)
            Layout.maximumWidth: maxAvailableWidth
            implicitHeight: 54
            implicitWidth: Layout.preferredWidth

            // Layered ambient blooming glow around Dynamic Island
            Rectangle {
                anchors.fill: islandPill
                anchors.margins: -6
                radius: 33
                color: root.theme ? root.theme.rgba(root.theme.accent, root.hasLiveActivity ? 0.14 : (root.isIslandExpanded ? 0.10 : 0.05)) : "#0d10b981"
                Behavior on color { ColorAnimation { duration: 220 } }
            }
            Rectangle {
                anchors.fill: islandPill
                anchors.margins: -2
                radius: 29
                color: "transparent"
                border.width: 2
                border.color: root.theme ? root.theme.rgba(root.theme.accent, root.hasLiveActivity ? 0.24 : 0.10) : "#1a10b981"
                Behavior on border.color { ColorAnimation { duration: 220 } }
            }

            Rectangle {
                id: islandPill
                anchors.fill: parent
                radius: 27
                clip: true
                color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.96) : "#14171e"
                border.width: 1
                border.color: root.hasLiveActivity
                    ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#5510b981")
                    : (root.theme ? root.theme.borderSubtle : "#1affffff")

                // Top specular glass highlight
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: "#3dffffff" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Row {
                    id: islandRow
                    anchors.centerIn: parent
                    spacing: 6

                    Item {
                        id: navIconsStrip
                        width: 4 * 48 + 3 * 4
                        height: 40
                        anchors.verticalCenter: parent.verticalCenter

                        // Soft blooming aura following the active pill
                        Rectangle {
                            width: 60
                            height: 50
                            radius: 25
                            x: slidingActivePill.x - 6
                            y: -5
                            color: root.theme ? root.theme.rgba(root.theme.accent, 0.28) : "#4410b981"
                        }

                        Rectangle {
                            id: slidingActivePill
                            width: 48
                            height: 40
                            radius: 20
                            y: 0
                            x: {
                                var idx = 0
                                for (var i = 0; i < root.navTabs.length; i++) {
                                    if (root.navTabs[i].id === root.currentTab) {
                                        idx = i
                                        break
                                    }
                                }
                                return idx * 52
                            }
                            color: root.theme ? root.theme.accent : "#10b981"

                            // Specular top sheen on active pill
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 1
                                height: 1
                                color: "#55ffffff"
                            }

                            Behavior on x {
                                SpringAnimation { spring: 4.5; damping: 0.35; mass: 0.8 }
                            }
                        }

                        Row {
                            anchors.fill: parent
                            spacing: 4

                            Repeater {
                                model: root.navTabs
                                delegate: Item {
                                    id: navTabDelegate
                                    width: 48
                                    height: 40
                                    readonly property bool isActive: root.currentTab === modelData.id

                                    scale: tabArea.pressed ? 0.94 : (tabArea.containsMouse ? 1.05 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        radius: 18
                                        color: !navTabDelegate.isActive && tabArea.containsMouse ? "#14ffffff" : "transparent"
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        width: 17
                                        height: 17
                                        name: modelData.icon
                                        color: parent.isActive ? "#ffffff" : (tabArea.containsMouse ? "#f3f4f6" : "#9ca3af")
                                        strokeWidth: parent.isActive ? 2.3 : 2.0
                                    }

                                    MouseArea {
                                        id: tabArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            root.hoveredTabLabel = modelData.label
                                            var pt = navTabDelegate.mapToItem(root, navTabDelegate.width * 0.5, 0)
                                            root.hoveredTabCenterX = pt.x
                                        }
                                        onExited: {
                                            if (root.hoveredTabLabel === modelData.label) {
                                                root.hoveredTabLabel = ""
                                            }
                                        }
                                        onClicked: root.tabSelected(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Live Activity: Launching / Downloading or Running Session
                    Row {
                        id: liveActivityRow
                        visible: root.hasLiveActivity && islandWrapper.maxAvailableWidth >= navIconsStrip.width + 130
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        readonly property real budgetForLive: Math.max(80, islandWrapper.maxAvailableWidth - navIconsStrip.width - (closeIslandBtnRow.visible ? closeIslandBtnRow.width + 12 : 0) - 42)

                        Rectangle {
                            width: 1
                            height: 24
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#22ffffff"
                        }

                        // Progress activity when launching/installing
                        Row {
                            visible: root.controller && root.controller.is_launching && root.controller.playing_instance_id.length === 0 || (root.controller && root.controller.launch_progress > 0 && root.controller.launch_progress < 100)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Column {
                                width: Math.min(165, Math.max(60, liveActivityRow.budgetForLive - 14))
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                RowLayout {
                                    width: parent.width
                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: root.controller ? root.controller.launch_status : ""
                                        color: "#e5e7eb"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 10
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: (root.controller ? root.controller.launch_progress : 0) + "%"
                                        color: root.theme ? root.theme.accent : "#10b981"
                                        font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 4
                                    radius: 2
                                    color: "#26ffffff"
                                    Rectangle {
                                        width: parent.width * Math.min(1.0, Math.max(0.05, (root.controller ? root.controller.launch_progress : 0) / 100.0))
                                        height: parent.height
                                        radius: 2
                                        color: root.theme ? root.theme.accent : "#10b981"
                                        Behavior on width { NumberAnimation { duration: 150 } }
                                    }
                                }
                            }
                        }

                        // Running session pill
                        Row {
                            visible: root.controller && root.controller.playing_instance_id.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            InstanceIcon {
                                width: 22
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                            }

                            Column {
                                id: sessionMetaCol
                                readonly property real reservedBtnsW: logsPillBtn.width + stopPillBtn.width + 44
                                width: Math.min(170, Math.max(48, liveActivityRow.budgetForLive - reservedBtnsW))
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: root.instancesModel ? root.instancesModel.selected_name : "Minecraft"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Row {
                                    width: parent.width
                                    spacing: 4
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: root.theme ? root.theme.accent : "#10b981"
                                    }
                                    Text {
                                        width: parent.width - 10
                                        text: ((root.theme ? root.theme.tr("in_game_dot") : "En partida · ")) + root.formatElapsed(root.sessionSeconds)
                                        color: root.theme ? root.theme.accent : "#10b981"
                                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Rectangle {
                                id: logsPillBtn
                                height: 26
                                width: logsBtnRow.implicitWidth + 12
                                radius: 13
                                anchors.verticalCenter: parent.verticalCenter
                                color: logsArea.containsMouse ? "#26ffffff" : "#14ffffff"
                                border.width: 1
                                border.color: logsArea.containsMouse ? "#44ffffff" : "#22ffffff"

                                Row {
                                    id: logsBtnRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Icon { width: 12; height: 12; name: "terminal"; color: "#e5e7eb"; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: root.theme ? root.theme.tr("logs_short") : "Logs"; color: "#e5e7eb"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea {
                                    id: logsArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openLogsModal()
                                }
                            }

                            Rectangle {
                                id: stopPillBtn
                                height: 26
                                width: stopBtnRow.implicitWidth + 12
                                radius: 13
                                anchors.verticalCenter: parent.verticalCenter
                                color: stopArea.containsMouse ? "#45ef4444" : "#28ef4444"
                                border.width: 1
                                border.color: stopArea.containsMouse ? "#99ef4444" : "#59ef4444"

                                Row {
                                    id: stopBtnRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Icon { width: 10; height: 10; name: "square"; filled: true; color: "#fca5a5"; anchors.verticalCenter: parent.verticalCenter }
                                    Text {
                                        text: root.theme ? root.theme.tr("stop_short") : "Detener"
                                        color: "#fecaca"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 11
                                        font.bold: true
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    id: stopArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.stop_instance()
                                }
                            }
                        }
                    }

                    // Close expanded drawer button
                    Row {
                        id: closeIslandBtnRow
                        visible: root.isIslandExpanded && root.currentTab !== "instances"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 1
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#22ffffff"
                        }

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: closeIslandArea.containsMouse ? "#22ffffff" : "transparent"

                            Icon {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                name: "x"
                                color: closeIslandArea.containsMouse ? "#ffffff" : "#9ca3af"
                            }

                            MouseArea {
                                id: closeIslandArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeIsland()
                            }
                        }
                    }
                }
            }
        }

        // Balance spacer right
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: 4
        }

        // Right: Symmetric + Nueva Estancia (40px, r20) + Split Account Capsule (40px, r20)
        Row {
            id: rightActions
            Layout.alignment: Qt.AlignVCenter
            spacing: 10

            // New Instance pill with hover bloom + top specular hairline
            Item {
                width: newInstRow.implicitWidth + 28
                height: 40
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: 24
                    opacity: newInstArea.containsMouse ? 1.0 : 0.0
                    color: root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#3810b981"
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 20
                    clip: true
                    color: newInstArea.containsMouse
                        ? (root.theme ? root.theme.rgba(root.theme.bgElevated, 0.96) : "#1b1f28")
                        : (root.theme ? root.theme.rgba(root.theme.bgSurface, 0.92) : "#14171e")
                    border.width: 1
                    border.color: newInstArea.containsMouse
                        ? (root.theme ? root.theme.rgba(root.theme.accent, 0.65) : "#10b981")
                        : "#22ffffff"
                    scale: newInstArea.pressed ? 0.96 : 1.0
                    Behavior on scale { NumberAnimation { duration: 100 } }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        height: 1
                        color: newInstArea.containsMouse ? "#45ffffff" : "#22ffffff"
                    }

                    Row {
                        id: newInstRow
                        anchors.centerIn: parent
                        spacing: 7
                        Icon {
                            width: 14
                            height: 14
                            anchors.verticalCenter: parent.verticalCenter
                            name: "plus"
                            color: root.theme ? root.theme.accent : "#10b981"
                        }
                        Text {
                            visible: root.showNewInstLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.theme ? root.theme.tr("new_instance") : "Nueva Estancia"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: newInstArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openCreateInstance()
                    }
                }
            }

            // Split Account Capsule (identical 40px height & 20px pill radius)
            Rectangle {
                id: accountCapsule
                height: 40
                width: leftAccBtn.width + 1 + rightAccChevron.width
                radius: 20
                clip: true
                anchors.verticalCenter: parent.verticalCenter
                color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.92) : "#14171e"
                border.width: 1
                border.color: (root.accountMenuOpen || accMainArea.containsMouse || accChevronArea.containsMouse)
                    ? (root.theme ? root.theme.rgba(root.theme.accent, 0.55) : "#10b981")
                    : "#22ffffff"

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: 1
                    color: "#22ffffff"
                }

                Row {
                    anchors.fill: parent

                    Item {
                        id: leftAccBtn
                        width: accInnerRow.implicitWidth + 24
                        height: parent.height

                        Row {
                            id: accInnerRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.controller ? root.controller.active_account_name : "GhostPlayer"
                                color: accMainArea.containsMouse ? "#ffffff" : "#e5e7eb"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                font.bold: true
                                width: Math.min(implicitWidth, 128)
                                elide: Text.ElideRight
                            }

                            PlayerHead {
                                width: 26
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                username: root.controller ? root.controller.active_account_name : "GhostPlayer"
                                uuid: root.controller ? root.controller.active_account_uuid : ""
                                skinUrl: root.controller ? root.controller.active_account_skin : ""
                            }
                        }

                        MouseArea {
                            id: accMainArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.accountMenuOpen = false
                                root.openAccountModal()
                            }
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        color: "#1fffffff"
                    }

                    Item {
                        id: rightAccChevron
                        width: 28
                        height: parent.height

                        Icon {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            name: "chevron-down"
                            color: accChevronArea.containsMouse ? "#ffffff" : "#9ca3af"
                            rotation: root.accountMenuOpen ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }

                        MouseArea {
                            id: accChevronArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.accountMenuOpen = !root.accountMenuOpen
                        }
                    }
                }
            }
        }
    }

    // Floating Hover Tooltip below Dynamic Island
    Rectangle {
        visible: root.hoveredTabLabel.length > 0
        x: Math.max(12, Math.min(root.width - width - 12, root.hoveredTabCenterX - width * 0.5))
        y: islandWrapper.y + islandWrapper.height + 6
        width: tipText.implicitWidth + 20
        height: 22
        radius: 11
        color: root.theme ? root.theme.bgElevated : "#1b1f28"
        border.width: 1
        border.color: "#29ffffff"
        z: 60

        Text {
            id: tipText
            anchors.centerIn: parent
            text: root.hoveredTabLabel
            color: "#f3f4f6"
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: 11
            font.bold: true
        }
    }

    // Quick Account Switcher Popover
    Rectangle {
        visible: root.accountMenuOpen
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.top: parent.bottom
        anchors.topMargin: -4
        width: 248
        height: switcherCol.implicitHeight + 16
        radius: 16
        color: root.theme ? root.theme.bgSurface : "#14171e"
        border.width: 1
        border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.35) : "#29ffffff"
        z: 100

        Column {
            id: switcherCol
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Text {
                x: 8
                text: root.theme ? root.theme.tr("quick_acc_switch") : "CAMBIO RÁPIDO DE CUENTA"
                color: "#9ca3af"
                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                font.pixelSize: 10
                font.bold: true
            }

            Repeater {
                model: root.accountsList
                delegate: Rectangle {
                    width: switcherCol.width
                    height: 40
                    radius: 10
                    color: modelData.is_active
                        ? (root.theme ? root.theme.rgba(root.theme.accent, 0.16) : "#2210b981")
                        : (swItemArea.containsMouse ? "#14ffffff" : "transparent")
                    border.width: modelData.is_active ? 1 : 0
                    border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.4) : "#10b981"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        PlayerHead {
                            width: 26
                            height: 26
                            username: modelData.username || "Player"
                            uuid: modelData.uuid || ""
                            skinUrl: (modelData.is_active && root.controller) ? root.controller.active_account_skin : (modelData.skin_url || "")
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: modelData.username || "Player"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.account_type === "Microsoft"
                                    ? (root.theme ? root.theme.tr("acc_ms_official") : "Microsoft Oficial")
                                    : (modelData.account_type === "ElyBy"
                                        ? (root.theme ? root.theme.tr("acc_elyby_short") : "Ely.by Auth")
                                        : (root.theme ? root.theme.tr("acc_offline_short") : "Perfil Offline"))
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                            }
                        }

                        Icon {
                            visible: modelData.is_active === true
                            width: 14
                            height: 14
                            name: "check"
                            color: root.theme ? root.theme.accent : "#10b981"
                        }
                    }

                    MouseArea {
                        id: swItemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.controller) root.controller.set_active_account(modelData.id)
                            root.accountMenuOpen = false
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: "#1affffff"
            }

            Rectangle {
                width: parent.width
                height: 32
                radius: 8
                color: manageAccArea.containsMouse ? "#14ffffff" : "transparent"

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    spacing: 6
                    Icon {
                        width: 13; height: 13; name: "user"
                        color: root.theme ? root.theme.accent : "#10b981"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.theme ? root.theme.tr("manage_acc_skins") : "Gestionar cuentas y skins..."
                        color: root.theme ? root.theme.accent : "#10b981"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: manageAccArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.accountMenuOpen = false
                        root.openAccountModal()
                    }
                }
            }
        }
    }
}
