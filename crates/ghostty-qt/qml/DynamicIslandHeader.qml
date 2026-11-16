import QtQuick
import QtQuick.Layouts
import "atoms"

Item {
    id: root
    height: 70
    z: 60

    property var theme
    property var controller
    property var instancesModel
    property string currentTab: "instances"
    property bool isIslandExpanded: false
    property string mascotMood: "idle"
    property int sessionSeconds: 0
    property bool accountMenuOpen: false
    property int hoveredIndex: -1
    property bool tooltipWarm: false
    property bool debugForcePlaying: false

    Timer {
        id: tooltipDelayTimer
        interval: 220
        onTriggered: if (root.hoveredIndex >= 0) root.tooltipWarm = true
    }
    Timer {
        id: tooltipCooldownTimer
        interval: 140
        onTriggered: if (root.hoveredIndex < 0) root.tooltipWarm = false
    }
    onHoveredIndexChanged: {
        if (hoveredIndex >= 0) {
            tooltipCooldownTimer.stop()
            if (!tooltipWarm) tooltipDelayTimer.restart()
        } else {
            tooltipDelayTimer.stop()
            tooltipCooldownTimer.restart()
        }
    }

    signal tabSelected(string tabId)
    signal closeIsland()
    signal openCreateInstance()
    signal openAccountModal()
    signal openLogsModal()
    signal mascotClicked()

    readonly property bool isPlaying: debugForcePlaying || (root.controller && root.controller.playing_instance_id.length > 0)
    readonly property bool hasLiveActivity: debugForcePlaying || (root.controller && (root.controller.is_launching || root.controller.playing_instance_id.length > 0))
    readonly property bool isDownloading: !debugForcePlaying && root.controller && ((root.controller.is_launching && !root.isPlaying) || (root.controller.launch_progress > 0 && root.controller.launch_progress < 100))
    readonly property bool showCloseBtn: root.isIslandExpanded && root.currentTab !== "instances"

    // Cálculo responsive REAL por espacio restante entre Marca + Acciones Derechas (cero solapamiento!)
    readonly property real baseLeftBrandW: 258 // Mascota 44 + GHOSTTY LAUNCHER
    readonly property real compactLeftBrandW: 146 // Mascota 44 + GHOSTTY
    readonly property real baseRightW: 365 // + Nueva Estancia (158) + Cuenta pill (195) + gap
    readonly property real compactRightW: 245 // [+] (40) + Cuenta pill (195) + gap
    readonly property real navStripW: 204 // 4 * 48 + 3 * 4
    readonly property real closeBtnReserve: root.showCloseBtn ? 38 : 0

    readonly property real liveReserveFull: root.hasLiveActivity ? (root.isPlaying ? 310 : 196) : 0
    readonly property real desiredFullW: 24 + navStripW + liveReserveFull + closeBtnReserve

    readonly property bool compactBrand: (root.width - 44 - baseLeftBrandW - baseRightW - 24) < desiredFullW
    readonly property bool showNewInstLabel: (root.width - 44 - (compactBrand ? compactLeftBrandW : baseLeftBrandW) - baseRightW - 24) >= (navStripW + 24 + (root.hasLiveActivity ? 255 : 0) + closeBtnReserve)
    readonly property real effectiveLeftW: compactBrand ? compactLeftBrandW : baseLeftBrandW
    readonly property real effectiveRightW: showNewInstLabel ? baseRightW : compactRightW
    readonly property real maxAvailableCenterW: Math.max(navStripW + 24, root.width - 44 - effectiveLeftW - effectiveRightW - 24)
    readonly property bool compactLogsBtn: (maxAvailableCenterW - navStripW - closeBtnReserve - 24) < 300

    readonly property var accountsList: {
        try { return JSON.parse(root.controller ? root.controller.accounts_json : "[]") }
        catch (e) { return [] }
    }
    readonly property string activeAccountSkin: root.controller ? root.controller.active_account_skin : ""
    readonly property int activeTabIdx: currentTab === "discover" ? 1 : (currentTab === "mods" ? 2 : (currentTab === "settings" ? 3 : 0))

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

    RowLayout {
        id: headerLayout
        anchors.fill: parent
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        spacing: 12

        // Izquierda: Mascota limpia sin recuadro + GHOSTTY LAUNCHER en Inter ExtraBold
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 12
            GhosttyMascot {
                theme: root.theme
                mood: root.mascotMood
                size: "sm"
                showFrame: false
                onMascotTapped: root.mascotClicked()
            }
            Row {
                spacing: 6
                Layout.alignment: Qt.AlignVCenter
                Text {
                    text: "GHOSTTY"
                    color: root.theme ? root.theme.textPrimary : "#f4f6f9"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: 19
                    font.weight: Font.ExtraBold
                    font.letterSpacing: -0.3
                }
                Text {
                    visible: !root.compactBrand
                    text: "LAUNCHER"
                    color: root.theme ? root.theme.accent : "#10b981"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: 19
                    font.weight: Font.ExtraBold
                    font.letterSpacing: -0.3
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Centro: Isla Dinámica flotante con sliding pill + tooltips + live activity anti-solapamiento
        Item {
            id: islandWrapper
            Layout.alignment: Qt.AlignVCenter
            readonly property real targetW: 24 + root.navStripW + (root.hasLiveActivity ? (root.isPlaying ? (root.compactLogsBtn ? 248 : 300) : 188) : 0) + root.closeBtnReserve
            readonly property real clampedW: Math.min(root.maxAvailableCenterW, targetW)
            Layout.preferredWidth: clampedW
            implicitHeight: 54
            implicitWidth: Layout.preferredWidth

            Behavior on Layout.preferredWidth {
                SpringAnimation {
                    spring: root.theme ? root.theme.islandSpring : 4.8
                    damping: 0.56
                    epsilon: 0.5
                }
            }

            Rectangle {
                id: islandPill
                anchors.fill: parent
                radius: 27
                color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.95) : "#f212151b"
                border.width: 1
                border.color: "#17ffffff"

                SoftGlow {
                    anchors.fill: parent; z: -1; radius: 27; shadowOnly: true; shadowColor: "#bf000000"; shadowBlur: 0.72; shadowOffsetY: 8
                }

                PointerGlow {
                    theme: root.theme
                    glowRadius: 92
                    maxOpacity: 0.16
                    cornerRadius: 27
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    // 4 Tabs con Sliding Active Pill animado con Spring physics (Apple Dynamic Island feel)
                    Item {
                        Layout.preferredWidth: root.navStripW
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter

                        Rectangle {
                            id: slidingPill
                            y: 0
                            width: 48
                            height: 40
                            radius: 20
                            x: root.activeTabIdx * 52
                            color: root.theme ? root.theme.accent : "#10b981"
                            Behavior on x {
                                SpringAnimation {
                                    spring: root.theme ? root.theme.islandSpring : 4.8
                                    damping: root.theme ? root.theme.islandDamp : 0.46
                                    epsilon: 0.2
                                }
                            }
                            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                        }

                        Row {
                            spacing: 4
                            Repeater {
                                model: [
                                    { id: "instances", icon: "gamepad", labelKey: "nav_instances" },
                                    { id: "discover",  icon: "compass", labelKey: "nav_discover" },
                                    { id: "mods",      icon: "package", labelKey: "nav_mods" },
                                    { id: "settings",  icon: "settings", labelKey: "nav_settings" }
                                ]
                                delegate: Item {
                                    required property var modelData
                                    required property int index
                                    width: 48; height: 40
                                    readonly property bool active: root.currentTab === modelData.id && (modelData.id === "instances" || root.isIslandExpanded)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 20
                                        color: "#12ffffff"
                                        opacity: (!parent.active && tabArea.containsMouse) ? 1.0 : 0.0
                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: root.theme ? root.theme.durFast : 140
                                                easing.type: Easing.BezierSpline
                                                easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
                                            }
                                        }
                                    }

                                    // Emil Kowalski: scale(0.94) solo al presionar, cero zoom en hover
                                    scale: tabArea.pressed ? 0.94 : 1.0
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: root.theme ? root.theme.durPress : 110
                                            easing.type: Easing.BezierSpline
                                            easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
                                        }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        width: 19; height: 19
                                        name: modelData.icon
                                        color: parent.active ? (root.theme ? root.theme.accentFg : "#ffffff") : (tabArea.containsMouse ? "#f4f6f9" : "#9ca3af")
                                    }

                                    MouseArea {
                                        id: tabArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.hoveredIndex = index
                                        onExited: if (root.hoveredIndex === index) root.hoveredIndex = -1
                                        onClicked: root.tabSelected(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Live Activity con clip: true estricto para JAMÁS superponerse
                    RowLayout {
                        visible: root.hasLiveActivity && islandWrapper.clampedW >= (root.navStripW + 135)
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        clip: true
                        spacing: 8

                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 24; color: "#14ffffff" }

                        // Estado descargando/iniciando
                        ColumnLayout {
                            visible: root.isDownloading
                            Layout.fillWidth: true
                            Layout.minimumWidth: 50
                            clip: true
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 4
                                Text {
                                    Layout.fillWidth: true; Layout.minimumWidth: 0
                                    text: root.controller ? root.controller.launch_status : ""
                                    color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight
                                }
                                Text {
                                    text: (root.controller ? root.controller.launch_progress : 0) + "%"
                                    color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.DemiBold
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 2.5; color: "#1affffff"
                                Rectangle {
                                    width: parent.width * Math.min(1.0, Math.max(0.05, (root.controller ? root.controller.launch_progress : 0) / 100.0))
                                    height: parent.height; radius: 2.5; color: root.theme ? root.theme.accent : "#10b981"
                                    Behavior on width { NumberAnimation { duration: 150 } }
                                }
                            }
                        }

                        // Estado en partida
                        RowLayout {
                            visible: root.isPlaying
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 7

                            InstanceIcon {
                                Layout.preferredWidth: 22; Layout.preferredHeight: 22
                                iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 48
                                clip: true
                                spacing: 1
                                RowLayout {
                                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 5
                                    Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5; color: "#34d399" }
                                    Text {
                                        Layout.fillWidth: true; Layout.minimumWidth: 0
                                        text: root.instancesModel ? root.instancesModel.selected_name : "Minecraft"
                                        color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideRight
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true; Layout.minimumWidth: 0
                                    text: (root.theme ? root.theme.tr("in_game_dot") : "EN PARTIDA · ").toUpperCase() + root.formatElapsed(root.sessionSeconds)
                                    color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.features: root.theme ? root.theme.tnumFeatures : ({})
                                    font.pixelSize: 9; elide: Text.ElideRight
                                }
                            }

                            GhostButton {
                                theme: root.theme; buttonHeight: 28; cornerRadius: 14; pixelSize: 11; horizontalPadding: 9
                                compact: root.compactLogsBtn
                                iconName: "terminal"
                                text: root.theme ? root.theme.tr("logs_short") : "Logs"
                                onClicked: root.openLogsModal()
                            }

                            GhostButton {
                                theme: root.theme; variant: "danger"; buttonHeight: 28; cornerRadius: 14; pixelSize: 11; horizontalPadding: 10
                                iconName: "square"; iconFilled: true
                                text: root.theme ? root.theme.tr("stop_short") : "Detener"
                                onClicked: if (root.controller) root.controller.stop_instance()
                            }
                        }
                    }

                    // Botón cerrar drawer
                    GhostButton {
                        visible: root.showCloseBtn
                        theme: root.theme; compact: true; buttonHeight: 32; cornerRadius: 16; iconName: "close"; pixelSize: 12
                        onClicked: root.closeIsland()
                    }
                }
            }

            // Tooltip flotante debajo en hover (Emil Kowalski skip-delay + easeOut)
            Rectangle {
                id: navTooltip
                property int lastIdx: 0
                visible: opacity > 0.01
                opacity: (root.hoveredIndex >= 0 && root.tooltipWarm) ? 1.0 : 0.0
                x: 12 + lastIdx * 52 + 24 - width * 0.5
                y: (root.hoveredIndex >= 0 && root.tooltipWarm) ? (islandPill.height + 8) : (islandPill.height + 4)
                width: hoverTipTxt.implicitWidth + 22
                height: 26
                radius: 13
                color: root.theme ? root.theme.bgElevated : "#1d222c"
                border.width: 1
                border.color: root.theme ? root.theme.borderStrong : "#1fffffff"
                z: 200
                Connections {
                    target: root
                    function onHoveredIndexChanged() {
                        if (root.hoveredIndex >= 0) navTooltip.lastIdx = root.hoveredIndex
                    }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 130; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                }
                Behavior on y {
                    NumberAnimation { duration: 130; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                }
                Behavior on x {
                    enabled: root.tooltipWarm
                    NumberAnimation { duration: 130; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                }
                Text {
                    id: hoverTipTxt
                    anchors.centerIn: parent
                    color: "#f4f6f9"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 11; font.weight: Font.DemiBold
                    text: {
                        var keys = ["nav_instances", "nav_discover", "nav_mods", "nav_settings"]
                        return (root.theme) ? root.theme.tr(keys[Math.max(0, Math.min(3, navTooltip.lastIdx))]) : ""
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Derecha: + Nueva Instancia + Split Pill Cuenta
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 10

            GhostButton {
                theme: root.theme
                buttonHeight: 40
                cornerRadius: 20
                horizontalPadding: 15
                pixelSize: 12
                compact: !root.showNewInstLabel
                iconName: "plus"
                text: root.theme ? root.theme.tr("new_instance") : "Nueva Instancia"
                onClicked: root.openCreateInstance()
            }

            Rectangle {
                id: accountSplit
                Layout.preferredHeight: 40
                Layout.preferredWidth: accNameRow.implicitWidth + 52
                radius: 20
                color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.92) : "#eb12151b"
                border.width: 1
                border.color: root.accountMenuOpen
                    ? (root.theme ? root.theme.accent : "#10b981")
                    : ((accMainArea.containsMouse || chevArea.containsMouse) ? (root.theme ? root.theme.rgba(root.theme.accent, 0.36) : "#4410b981") : "#14ffffff")

                scale: (accMainArea.pressed || chevArea.pressed) ? 0.975 : 1.0
                Behavior on scale {
                    NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                }
                Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                PointerGlow {
                    theme: root.theme
                    cornerRadius: 20
                    glowRadius: 86
                    maxOpacity: 0.22
                    activeOverride: accMainArea.containsMouse || chevArea.containsMouse
                    manualX: chevArea.containsMouse ? (accSplitRow.width - 32 + chevArea.mouseX) : (accMainArea.containsMouse ? accMainArea.mouseX : -1)
                    manualY: chevArea.containsMouse ? chevArea.mouseY : (accMainArea.containsMouse ? accMainArea.mouseY : -1)
                }

                RowLayout {
                    id: accSplitRow
                    anchors.fill: parent
                    spacing: 0

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Row {
                            id: accNameRow
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.controller ? root.controller.active_account_name : "GhostPlayer"
                                color: accMainArea.containsMouse ? "#ffffff" : "#e2e7ef"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12; font.weight: Font.Medium
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 118)
                            }
                            PlayerHead {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26; height: 26
                                username: root.controller ? root.controller.active_account_name : "GhostPlayer"
                                skinUrl: root.activeAccountSkin
                                theme: root.theme
                            }
                        }
                        MouseArea {
                            id: accMainArea
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.accountMenuOpen = false; root.openAccountModal() }
                        }
                    }

                    Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: "#14ffffff" }

                    Item {
                        Layout.preferredWidth: 32
                        Layout.fillHeight: true
                        Icon {
                            anchors.centerIn: parent; width: 13; height: 13; name: "chevron_down"
                            color: root.accountMenuOpen ? (root.theme ? root.theme.accent : "#10b981") : (chevArea.containsMouse ? "#f4f6f9" : "#9ca3af")
                            rotation: root.accountMenuOpen ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                        }
                        MouseArea {
                            id: chevArea
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.accountMenuOpen = !root.accountMenuOpen
                        }
                    }
                }

                AccountQuickPopover {
                    theme: root.theme
                    controller: root.controller
                    accountsList: root.accountsList
                    isOpen: root.accountMenuOpen
                    anchors.right: parent.right
                    anchors.top: parent.bottom
                    anchors.topMargin: 8
                    onCloseRequested: root.accountMenuOpen = false
                    onOpenAccountsModal: root.openAccountModal()
                }
            }
        }
    }
}
