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
    signal openLogsModal(string instanceId)
    signal mascotClicked()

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
    readonly property bool showCloseBtn: root.isIslandExpanded && root.currentTab !== "instances"
    readonly property bool expandedLiveCard: root.hasLiveActivity && !root.showCloseBtn

    // Isla centrada en toda la ventana: cálculo simétrico respecto al centro geométrico real
    readonly property real baseLeftBrandW: 258
    readonly property real compactLeftBrandW: 146
    readonly property real baseRightW: 365
    readonly property real compactRightW: 245
    readonly property real navStripW: 204
    readonly property real closeBtnReserve: root.showCloseBtn ? 42 : 0
    readonly property real targetIslandW: root.expandedLiveCard ? 256 : (24 + navStripW + closeBtnReserve)
    readonly property real halfIslandReserve: Math.max(128, targetIslandW * 0.5)
    readonly property real availableSideW: root.width * 0.5 - 22 - halfIslandReserve - 14

    readonly property bool compactBrand: availableSideW < baseLeftBrandW
    readonly property bool showNewInstLabel: availableSideW >= baseRightW
    readonly property real maxAvailableCenterW: Math.max(navStripW + 24, root.width - 44 - (compactBrand ? compactLeftBrandW : baseLeftBrandW) - (showNewInstLabel ? baseRightW : compactRightW) - 24)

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
                bubblePosition: "bottom"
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

    // Isla Dinámica única centrada al ancho completo de la ventana; crece verticalmente en una sola tarjeta continua
    Item {
        id: islandWrapper
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        z: 50
        width: Math.min(root.maxAvailableCenterW, root.targetIslandW)
        height: root.expandedLiveCard ? (54 + 1 + liveCardBody.implicitHeight + 14) : 54

        Behavior on width {
            SpringAnimation {
                spring: root.theme ? root.theme.islandSpring : 4.8
                damping: 0.56
                epsilon: 0.5
            }
        }
        Behavior on height {
            SpringAnimation {
                spring: root.theme ? root.theme.islandSpring : 4.8
                damping: 0.58
                epsilon: 0.5
            }
        }

        SoftGlow {
            anchors.fill: islandPill
            z: -1
            radius: islandPill.radius
            shadowOnly: true
            shadowColor: "#bf000000"
            shadowBlur: 0.72
            shadowOffsetY: 8
        }

        Rectangle {
            id: islandPill
            anchors.fill: parent
            radius: root.expandedLiveCard ? 20 : 27
            clip: true
            color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.96) : "#f512151b"
            border.width: 1
            border.color: (root.expandedLiveCard && root.isPlaying && root.theme) ? root.theme.accentBorder : "#17ffffff"

            Behavior on radius {
                NumberAnimation { duration: root.theme ? root.theme.durDrawer : 200; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeDrawer : [0.32, 0.72, 0.0, 1.0] }
            }
            Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

            PointerGlow {
                theme: root.theme
                glowRadius: 110
                maxOpacity: 0.16
                cornerRadius: islandPill.radius
            }

            // Fila superior: pestañas centradas + cierre opcional
            Item {
                id: topNavArea
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 54

                Row {
                    id: navRowTop
                    anchors.centerIn: parent
                    spacing: 8

                    Item {
                        id: navStripBox
                        width: root.navStripW
                        height: 40
                        anchors.verticalCenter: parent.verticalCenter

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

                                    // En pestañas secundarias indica actividad activa aunque la extensión esté plegada
                                    Icon {
                                        visible: modelData.id === "instances" && root.hasLiveActivity && root.showCloseBtn
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 5
                                        anchors.rightMargin: 6
                                        width: 9; height: 9; size: 9
                                        name: "loader"
                                        spinning: root.hasLiveActivity && root.showCloseBtn && root.visible
                                        color: "#34d399"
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

                    GhostButton {
                        visible: root.showCloseBtn
                        anchors.verticalCenter: parent.verticalCenter
                        theme: root.theme; compact: true; buttonHeight: 32; cornerRadius: 16; iconName: "close"; pixelSize: 12
                        onClicked: root.closeIsland()
                    }
                }
            }

            // Divisor sutil interior cuando la isla se extiende verticalmente
            Rectangle {
                id: liveDivider
                anchors.top: topNavArea.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                height: 1
                color: "#16ffffff"
                opacity: root.expandedLiveCard ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: root.theme ? root.theme.durFast : 140 } }
            }

            // Extensión vertical unificada dentro de la misma isla (título arriba, acciones abajo)
            ColumnLayout {
                id: liveCardBody
                anchors.top: liveDivider.bottom
                anchors.topMargin: 6
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 6
                opacity: root.expandedLiveCard ? 1.0 : 0.0
                enabled: root.expandedLiveCard
                Behavior on opacity { NumberAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7

                    InstanceIcon {
                        Layout.preferredWidth: 18; Layout.preferredHeight: 18
                        iconSource: root.activeRuntimeInstance
                            ? (root.activeRuntimeInstance.icon || "minecraft")
                            : (root.instancesModel ? root.instancesModel.selected_icon : "minecraft")
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 60
                        text: root.isDownloading
                            ? (root.controller ? root.controller.launch_status : "")
                            : (root.activeRuntimeInstance
                                ? root.activeRuntimeInstance.name
                                : (root.instancesModel ? root.instancesModel.selected_name : "Minecraft"))
                        color: "#f4f6f9"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Icon {
                        visible: root.isPlaying
                        Layout.preferredWidth: 11; Layout.preferredHeight: 11; size: 11
                        name: "loader"
                        spinning: root.expandedLiveCard && root.isPlaying
                        color: "#34d399"
                    }

                    Text {
                        text: root.isDownloading
                            ? ((root.controller ? root.controller.launch_progress : 0) + "%")
                            : root.formatElapsed(root.sessionSeconds)
                        color: root.isDownloading ? (root.theme ? root.theme.accent : "#10b981") : "#34d399"
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.features: root.theme ? root.theme.tnumFeatures : ({})
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    visible: root.isDownloading
                    Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2; color: "#1affffff"
                    Rectangle {
                        width: parent.width * Math.min(1.0, Math.max(0.05, (root.controller ? root.controller.launch_progress : 0) / 100.0))
                        height: parent.height; radius: 2; color: root.theme ? root.theme.accent : "#10b981"
                        Behavior on width { NumberAnimation { duration: 150 } }
                    }
                }

                RowLayout {
                    visible: root.isPlaying
                    Layout.fillWidth: true
                    spacing: 6

                    GhostButton {
                        Layout.fillWidth: true
                        fillWidth: true
                        theme: root.theme; buttonHeight: 24; cornerRadius: 9; pixelSize: 10; horizontalPadding: 8
                        iconName: "terminal"
                        text: root.theme ? root.theme.tr("logs_short") : "Logs"
                        onClicked: root.openLogsModal(root.activeRuntimeId)
                    }

                    GhostButton {
                        Layout.fillWidth: true
                        fillWidth: true
                        theme: root.theme; variant: "danger"; buttonHeight: 24; cornerRadius: 9; pixelSize: 10; horizontalPadding: 8
                        iconName: "square"; iconFilled: true
                        text: root.theme ? root.theme.tr("stop_short") : "Detener"
                        onClicked: if (root.controller) root.controller.stop_instance()
                    }
                }
            }
        }

        // Tooltip flotante alineado exactamente bajo la pestaña activa en hover
        Rectangle {
            id: navTooltip
            property int lastIdx: 0
            visible: opacity > 0.01
            opacity: (root.hoveredIndex >= 0 && root.tooltipWarm) ? 1.0 : 0.0
            x: navRowTop.x + lastIdx * 52 + 24 - width * 0.5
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
}
