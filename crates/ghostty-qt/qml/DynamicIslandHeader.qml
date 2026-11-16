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

    // Left: Ghostty Mascot + GHOSTTY LAUNCHER
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 24
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        GhosttyMascot {
            theme: root.theme
            size: "sm"
            showFrame: false
            mood: (root.controller && root.controller.is_launching) ? "launching" :
                  ((root.controller && (root.controller.is_searching_discover || root.controller.is_downloading_java || root.controller.is_auditing_mods || root.controller.is_preparing_horizon)) ? "loading" :
                  ((root.controller && root.controller.playing_instance_id.length > 0) ? "happy" : "idle"))
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            Row {
                spacing: 6
                Text {
                    text: "GHOSTTY"
                    color: root.theme ? root.theme.textPrimary : "#f3f4f6"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: 20
                    font.bold: true
                    font.letterSpacing: 0.8
                }
                Text {
                    text: "LAUNCHER"
                    color: root.theme ? root.theme.accent : "#10b981"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: 20
                    font.bold: true
                    font.letterSpacing: 0.8
                }
            }
        }
    }

    // Center: Floating Dynamic Island
    Rectangle {
        id: islandPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        height: 54
        width: islandRow.implicitWidth + 24
        radius: 27
        color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.96) : "#14171e"
        border.width: 1
        border.color: root.theme ? root.theme.borderSubtle : "#1affffff"

        Behavior on width {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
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
                            width: 48
                            height: 40
                            readonly property bool isActive: root.currentTab === modelData.id

                            scale: tabArea.pressed ? 0.94 : (tabArea.containsMouse ? 1.04 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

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
                                    root.hoveredTabCenterX = islandPill.x + 12 + index * 52 + 24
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
                visible: root.controller && (root.controller.is_launching || root.controller.playing_instance_id.length > 0)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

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
                        width: 150
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        RowLayout {
                            width: parent.width
                            Text {
                                Layout.fillWidth: true
                                text: root.controller ? root.controller.launch_status : ""
                                color: "#e5e7eb"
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
                    spacing: 8

                    InstanceIcon {
                        width: 24
                        height: 24
                        anchors.verticalCenter: parent.verticalCenter
                        iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: root.instancesModel ? root.instancesModel.selected_name : "Minecraft"
                            color: "#f3f4f6"
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Row {
                            spacing: 4
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.theme ? root.theme.accent : "#10b981"
                            }
                            Text {
                                text: ((root.theme ? root.theme.tr("in_game_dot") : "En partida · ")) + root.formatElapsed(root.sessionSeconds)
                                color: root.theme ? root.theme.accent : "#10b981"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 10
                            }
                        }
                    }

                    Rectangle {
                        height: 26
                        width: logsBtnRow.implicitWidth + 14
                        radius: 13
                        anchors.verticalCenter: parent.verticalCenter
                        color: logsArea.containsMouse ? "#22ffffff" : "#12ffffff"
                        border.width: 1
                        border.color: "#1fffffff"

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
                        height: 26
                        width: stopBtnRow.implicitWidth + 14
                        radius: 13
                        anchors.verticalCenter: parent.verticalCenter
                        color: stopArea.containsMouse ? "#40ef4444" : "#26ef4444"
                        border.width: 1
                        border.color: "#59ef4444"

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

    // Floating Hover Tooltip below Dynamic Island
    Rectangle {
        visible: root.hoveredTabLabel.length > 0
        x: root.hoveredTabCenterX - width * 0.5
        y: islandPill.y + islandPill.height + 6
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

    // Right: Symmetric + Nueva Estancia (40px, r20) + Split Account Capsule (40px, r20)
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Rectangle {
            height: 40
            width: newInstRow.implicitWidth + 28
            radius: 20
            anchors.verticalCenter: parent.verticalCenter
            color: newInstArea.containsMouse
                ? (root.theme ? root.theme.rgba(root.theme.bgElevated, 0.96) : "#1b1f28")
                : (root.theme ? root.theme.rgba(root.theme.bgSurface, 0.92) : "#14171e")
            border.width: 1
            border.color: newInstArea.containsMouse
                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.55) : "#10b981")
                : "#1affffff"
            scale: newInstArea.pressed ? 0.96 : 1.0
            Behavior on scale { NumberAnimation { duration: 100 } }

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

        // Split Account Capsule (identical 40px height & 20px pill radius)
        Rectangle {
            id: accountCapsule
            height: 40
            width: leftAccBtn.width + 1 + rightAccChevron.width
            radius: 20
            anchors.verticalCenter: parent.verticalCenter
            color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.92) : "#14171e"
            border.width: 1
            border.color: root.accountMenuOpen
                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.55) : "#10b981")
                : "#1affffff"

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
