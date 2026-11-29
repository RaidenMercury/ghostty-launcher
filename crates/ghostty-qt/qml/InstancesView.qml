import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

Item {
    id: root
    property var theme
    property var controller
    property var instancesModel

    signal openCreateInstance()
    signal openInstanceSettings(string initialTab)
    signal openModsTab()
    signal openDiscoverTab()
    signal openLogsModal(string instanceId)
    signal heroPlayBoom(real mx, real my)
    signal requestContextMenu(real mx, real my, string kind, string name, string meta, bool fav, bool playing, string extraGroup)
    signal requestDeleteInstance(string instanceId, string instanceName)

    property string searchQuery: ""
    property string activeGroup: "all"
    property bool heroPaused: false
    property string draggingId: ""
    property int dragStartIndex: -1
    property int dragHoverIndex: -1
    property real dragOffsetY: 0
    property real dragStartGlobalY: 0
    readonly property int dragSlotStride: 76
    property bool showImportBar: false
    property string selectedMrpackUrl: ""
    property var customGroups: []
    property bool showNewGroupInput: false
    property bool exportMenuOpen: false

    function triggerImportDialog() { mrpackPickerModal.isOpen = true }
    TextEdit { id: modlistCopyHelper; visible: false }

    function resetDragState() { draggingId = ""; dragStartIndex = -1; dragHoverIndex = -1; dragOffsetY = 0 }
    function syncModelFilter() {
        if (root.instancesModel) {
            root.instancesModel.set_filter(root.searchQuery, root.activeGroup)
        }
    }

    onSearchQueryChanged: syncModelFilter()
    onActiveGroupChanged: syncModelFilter()
    onInstancesModelChanged: syncModelFilter()
    Component.onCompleted: {
        syncModelFilter()
        ensureHorizonStatusLoaded()
    }

    readonly property var allInstances: {
        try { return JSON.parse(instancesModel ? instancesModel.all_instances_json : "[]") }
        catch (e) { return [] }
    }

    readonly property int favCount: {
        var c = 0; for (var i = 0; i < allInstances.length; i++) if (allInstances[i].favorite) c++
        return c
    }
    readonly property int vanillaCount: {
        var c = 0; for (var i = 0; i < allInstances.length; i++) if ((allInstances[i].loader || "").toLowerCase() === "vanilla") c++
        return c
    }
    readonly property int modpackCount: {
        var c = 0; for (var i = 0; i < allInstances.length; i++) if ((allInstances[i].loader || "").toLowerCase() !== "vanilla") c++
        return c
    }

    readonly property var groupTabs: {
        var base = [
            { id: "all",       label: (root.theme ? root.theme.tr("all") : "TODOS").toUpperCase(),       count: allInstances.length, custom: false },
            { id: "favorites", label: (root.theme ? root.theme.tr("favorites") : "FAVORITOS").toUpperCase(), count: favCount, custom: false },
            { id: "vanilla",   label: (root.theme ? root.theme.tr("vanilla") : "VANILLA").toUpperCase(),   count: vanillaCount, custom: false },
            { id: "modpacks",  label: (root.theme ? root.theme.tr("modpacks") : "MODPACKS").toUpperCase(), count: modpackCount, custom: false }
        ]
        var seen = {}
        for (var i = 0; i < allInstances.length; i++) {
            var g = (allInstances[i].group || "").trim()
            if (g.length > 0 && !seen[g]) {
                seen[g] = true
                base.push({ id: "group:" + g, label: g.toUpperCase(), rawGroup: g, count: -1, custom: true })
            }
        }
        for (var j = 0; j < customGroups.length; j++) {
            var cg = customGroups[j].trim()
            if (cg.length > 0 && !seen[cg]) {
                seen[cg] = true
                base.push({ id: "group:" + cg, label: cg.toUpperCase(), rawGroup: cg, count: -1, custom: true })
            }
        }
        return base
    }

    readonly property var filteredInstances: {
        var q = searchQuery.trim().toLowerCase()
        var g = activeGroup
        var out = []
        for (var i = 0; i < allInstances.length; i++) {
            var it = allInstances[i]
            if (q.length > 0) {
                var m = (it.name || "").toLowerCase().indexOf(q) >= 0 || (it.mc_version || "").toLowerCase().indexOf(q) >= 0 || (it.loader || "").toLowerCase().indexOf(q) >= 0
                if (!m) continue
            }
            if (g === "favorites" && !it.favorite) continue
            if (g === "vanilla" && (it.loader || "").toLowerCase() !== "vanilla") continue
            if (g === "modpacks" && (it.loader || "").toLowerCase() === "vanilla") continue
            if (g.indexOf("group:") === 0 && (it.group || "") !== g.substring(6)) continue
            out.push(it)
        }
        return out
    }

    readonly property bool hasSelection: instancesModel ? (instancesModel.selected_id.length > 0) : false
    readonly property bool isHorizon: instancesModel && (instancesModel.selected_loader || "").toLowerCase() === "horizon"
    readonly property bool isPreparingHorizon: !!(controller && controller.is_preparing_horizon)
    readonly property bool isWorkingJavaOrHorizon: !!(controller && (controller.is_preparing_horizon || controller.is_downloading_java))
    readonly property bool isLaunchingSelected: controller && instancesModel && controller.is_launching && controller.launching_instance_id === instancesModel.selected_id
    readonly property bool isPlayingSelected: controller && instancesModel && controller.playing_instance_id === instancesModel.selected_id
    readonly property bool isLaunchingAny: controller && controller.is_launching
    readonly property bool isBusySelectedHero: root.isLaunchingSelected || root.isLaunchingAny || (root.isHorizon && root.isPreparingHorizon)
    readonly property int visibleInstanceCount: instancesModel ? instancesModel.filtered_count : filteredInstances.length
    readonly property string selectedGroup: instancesModel ? instancesModel.selected_group : ""

    readonly property string selectedResolutionText: instancesModel
        ? ((instancesModel.selected_res_width || 854) + "×" + (instancesModel.selected_res_height || 480) + (instancesModel.selected_fullscreen ? " · Fullscreen" : ""))
        : "854×480"

    onVisibleInstanceCountChanged: if (draggingId.length > 0) resetDragState()

    readonly property var horizonStatus: {
        try { return JSON.parse(controller ? controller.horizon_status_json : "null") }
        catch (e) { return null }
    }
    readonly property var horizonReleases: (horizonStatus && horizonStatus.recent_releases) ? horizonStatus.recent_releases : []

    function ensureHorizonStatusLoaded() {
        if (root.isHorizon && root.controller && (!root.horizonStatus || !root.horizonStatus.recent_releases)) {
            root.controller.fetch_horizon_status()
        }
    }

    onIsHorizonChanged: ensureHorizonStatusLoaded()

    function formatReleaseDate(iso) {
        if (!iso || iso.length < 10) return ""
        return iso.substring(0, 10)
    }

    function formatPlaytime(secs) {
        if (!secs || secs <= 0) return "0.0" + (root.theme ? root.theme.tr("hours_played") : " h jugadas")
        return (secs / 3600.0).toFixed(1) + (root.theme ? root.theme.tr("hours_played") : " h jugadas")
    }

    FilePickerModal {
        id: mrpackPickerModal
        theme: root.theme
        controller: root.controller
        extensionsCsv: "mrpack,zip"
        title: root.theme ? root.theme.tr("import_mrpack_title") : "Importar Modpack"
        subtitle: root.theme ? root.theme.tr("import_mrpack_sub") : "Selecciona un archivo .mrpack o .zip"
        acceptLabel: root.theme ? root.theme.tr("import_mrpack_accept") : "Importar Modpack"
        onFileSelected: function(filePath) {
            if (root.controller) {
                root.controller.import_mrpack_async(filePath, "")
                root.showImportBar = false
            } else {
                root.selectedMrpackUrl = filePath
                root.showImportBar = true
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 20

        // IZQUIERDA: Sidebar limpia (276..336px adaptable para holgura con fuente Minecraft)
        ColumnLayout {
            Layout.fillWidth: false
            Layout.preferredWidth: Math.min(336, Math.max(276, Math.round(root.width * 0.275)))
            Layout.minimumWidth: 272
            Layout.maximumWidth: 340
            Layout.fillHeight: true
            spacing: 11

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 36
                    leftIcon: "search"
                    placeholderText: root.theme ? root.theme.tr("search_instances") : "Buscar instancias..."
                    onEdited: function(val) { root.searchQuery = val }
                }

                GhostButton {
                    theme: root.theme
                    variant: "ghost"
                    compact: true
                    buttonHeight: 36
                    cornerRadius: 10
                    iconName: "upload"
                    pixelSize: 13
                    tooltipText: root.theme ? root.theme.tr("import_mrpack_title") : "Importar Modpack"
                    onClicked: mrpackPickerModal.isOpen = true
                }
            }

            // Filtros rápidos + Desplegable de Grupos (nunca recorta texto a 115%)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    PillFilter {
                        theme: root.theme
                        label: root.theme ? root.theme.tr("all") : "Todos"
                        count: root.allInstances.length
                        active: root.activeGroup === "all"
                        pillHeight: 26
                        onClicked: root.activeGroup = "all"
                    }

                    PillFilter {
                        theme: root.theme
                        label: root.theme ? root.theme.tr("favorites") : "Favoritos"
                        count: root.favCount
                        active: root.activeGroup === "favorites"
                        pillHeight: 26
                        onClicked: root.activeGroup = "favorites"
                    }

                    Item { Layout.fillWidth: true }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    GlassSelect {
                        id: groupSelect
                        Layout.fillWidth: true
                        theme: root.theme
                        controlHeight: 30
                        placeholder: root.theme ? root.theme.tr("group") : "Grupo"
                        currentValue: (root.activeGroup === "all" || root.activeGroup === "favorites") ? "all" : root.activeGroup
                        options: {
                            var opts = [
                                { value: "all",      label: (root.theme ? root.theme.tr("group") : "Grupo") + ": " + (root.theme ? root.theme.tr("all") : "Todos"), badge: "" + root.allInstances.length },
                                { value: "vanilla",  label: root.theme ? root.theme.tr("vanilla") : "Vanilla",       badge: "" + root.vanillaCount },
                                { value: "modpacks", label: root.theme ? root.theme.tr("modpacks") : "Modpacks",     badge: "" + root.modpackCount }
                            ]
                            for (var i = 0; i < root.groupTabs.length; i++) {
                                var gt = root.groupTabs[i]
                                if (gt.custom) {
                                    opts.push({ value: gt.id, label: gt.rawGroup, badge: "" })
                                }
                            }
                            return opts
                        }
                        onValueSelected: function(v) { root.activeGroup = v }
                    }

                    GhostButton {
                        theme: root.theme
                        compact: true
                        buttonHeight: 30
                        cornerRadius: 8
                        iconName: root.showNewGroupInput ? "close" : "plus"
                        pixelSize: 11
                        tooltipText: root.theme ? root.theme.tr("group") : "Nuevo grupo"
                        onClicked: root.showNewGroupInput = !root.showNewGroupInput
                    }
                }
            }

            RowLayout {
                visible: root.showNewGroupInput
                Layout.fillWidth: true
                spacing: 6
                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 30
                    cornerRadius: 9
                    placeholderText: root.theme ? root.theme.tr("name_placeholder") : "Nombre del grupo..."
                    onAccepted: {
                        var clean = text.trim()
                        if (clean.length > 0) {
                            var nxt = root.customGroups.slice(); nxt.push(clean); root.customGroups = nxt
                            root.activeGroup = "group:" + clean
                        }
                        text = ""; root.showNewGroupInput = false
                    }
                }
            }

            // Lista de Instancias con bleed amplio para sombras de drag sin recortes visibles
            Item {
                id: instListScope
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: -26
                Layout.rightMargin: -26
                Layout.topMargin: -10
                Layout.bottomMargin: -12
                clip: true

                ListView {
                    id: instListView
                    visible: root.visibleInstanceCount > 0
                    anchors.fill: parent
                    topMargin: 10
                    bottomMargin: 12
                    clip: false
                    spacing: 8
                    interactive: root.draggingId.length === 0
                    model: root.instancesModel
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                    }

                    displaced: Transition {
                        NumberAnimation {
                            properties: "y"
                            duration: root.theme ? root.theme.durBase : 180
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0]
                        }
                    }

                    MouseArea {
                        anchors.fill: parent; z: -1
                        acceptedButtons: Qt.RightButton
                        onClicked: function(mouse) {
                            var pt = mapToItem(root, mouse.x, mouse.y)
                            root.requestContextMenu(pt.x, pt.y, "empty", "GhosttyLauncher", "", false, false, "")
                        }
                    }

                    delegate: InstanceSidebarCard {
                        required property string instanceId
                        required property string name
                        required property string mcVersion
                        required property string loader
                        required property string icon
                        required property bool favorite
                        required property int maxRamMb
                        required property int index

                        width: instListView.width
                        dragScopeItem: instListScope
                        theme: root.theme
                        instId: instanceId
                        instName: name
                        instLoader: loader
                        instVersion: mcVersion
                        instIcon: icon
                        instFavorite: favorite
                        instRamMb: maxRamMb
                        isSelected: root.instancesModel && root.instancesModel.selected_id === instanceId
                        isRunning: root.controller && root.controller.playing_instance_id === instanceId
                        isDragging: root.draggingId === instanceId
                        visualOffsetY: {
                            if (root.draggingId.length === 0) return 0
                            if (isDragging) return root.dragOffsetY
                            if (root.dragStartIndex < 0 || root.dragHoverIndex < 0) return 0
                            if (index > root.dragStartIndex && index <= root.dragHoverIndex) return -root.dragSlotStride
                            if (index < root.dragStartIndex && index >= root.dragHoverIndex) return root.dragSlotStride
                            return 0
                        }
                        onSelectRequested: if (root.instancesModel) root.instancesModel.select_by_id(instanceId)
                        onLaunchRequested: if (root.controller) root.controller.launch_instance(instanceId)
                        onToggleFavoriteRequested: if (root.instancesModel) root.instancesModel.toggle_favorite_by_id(instanceId)
                        onContextMenuRequested: function(mx, my) {
                            var pt = mapToItem(root, mx, my)
                            root.requestContextMenu(pt.x, pt.y, "instance", name, loader.toUpperCase() + " " + mcVersion, favorite, isRunning, "")
                        }
                        onDragStarted: function(gy) {
                            root.draggingId = instanceId
                            root.dragStartIndex = index
                            root.dragHoverIndex = index
                            root.dragStartGlobalY = gy
                            root.dragOffsetY = 0
                        }
                        onDragMoved: function(gy) {
                            if (root.draggingId !== instanceId) return
                            root.dragOffsetY = gy - root.dragStartGlobalY
                            var delta = Math.round(root.dragOffsetY / root.dragSlotStride)
                            root.dragHoverIndex = Math.max(0, Math.min(root.visibleInstanceCount - 1, root.dragStartIndex + delta))
                        }
                        onDragEnded: {
                            if (root.draggingId === instanceId && root.dragHoverIndex >= 0 && root.dragHoverIndex !== root.dragStartIndex && root.instancesModel) {
                                var targetId = root.instancesModel.id_at_row(root.dragHoverIndex)
                                if (targetId.length > 0) {
                                    root.instancesModel.move_instance_to(instanceId, targetId)
                                }
                            }
                            root.resetDragState()
                        }
                    }
                }

                // Empty State
                ColumnLayout {
                    visible: root.visibleInstanceCount === 0
                    anchors.centerIn: parent
                    width: parent.width - 36
                    spacing: 10
                    GhosttyMascot { Layout.alignment: Qt.AlignHCenter; theme: root.theme; size: "md"; mood: "idle"; showFrame: false }
                    Text {
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        text: root.allInstances.length === 0
                            ? (root.theme ? root.theme.tr("instances_empty_title") : "Crea o selecciona una estancia para comenzar")
                            : (root.theme ? root.theme.tr("instances_empty_group") : "No encontramos estancias con ese filtro.")
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12
                    }
                    GhostButton {
                        visible: root.allInstances.length === 0
                        Layout.alignment: Qt.AlignHCenter
                        theme: root.theme; variant: "primary"; buttonHeight: 34; text: root.theme ? root.theme.tr("create_first_instance") : "+ Crear Primera Estancia"
                        onClicked: root.openCreateInstance()
                    }
                }
            }
        }

        // DERECHA: Panel Workbench Unificado (exacto a .workbench-panel 01_wk_instances.png)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: root.theme ? root.theme.bgSurface : "#12151b"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#14ffffff"
            clip: true

            HeroMovingCanvas {
                visible: root.hasSelection
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 330
                theme: root.theme
                iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                active: root.visible && !root.heroPaused
            }

            Flickable {
                id: heroFlickable
                visible: root.hasSelection
                anchors.fill: parent
                contentWidth: width
                contentHeight: detailCol.implicitHeight + 56
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                ColumnLayout {
                    id: detailCol
                    x: 28
                    y: 28
                    width: Math.max(0, heroFlickable.width - 56)
                    spacing: 20

                    // Espaciador superior atmosférico del Hero (matching 01_wk_instances.png)
                    Item { Layout.preferredHeight: 28 }

                    // Hero Principal: Izquierda (título, play y acciones) + Derecha (Personaje 3D grande)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 20

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 16

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 16

                                Rectangle {
                                    Layout.preferredWidth: 64
                                    Layout.preferredHeight: 64
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 14
                                    color: "#77090b0f"
                                    border.width: 1
                                    border.color: "#14ffffff"
                                    InstanceIcon {
                                        anchors.centerIn: parent
                                        width: 46; height: 46
                                        iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 160
                                    spacing: 6

                                    Row {
                                        spacing: 7
                                        Rectangle {
                                            height: 22; width: badgeLoader.implicitWidth + 14; radius: 6
                                            color: root.theme ? root.theme.accentSoft : "#2210b981"
                                            border.width: 1; border.color: root.theme ? root.theme.accentBorder : "#4410b981"
                                            Text {
                                                id: badgeLoader; anchors.centerIn: parent
                                                text: root.instancesModel ? (root.instancesModel.selected_loader.toUpperCase() + " · " + root.instancesModel.selected_version) : ""
                                                color: root.theme ? root.theme.accent : "#10b981"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Medium
                                            }
                                        }
                                        Rectangle {
                                            visible: root.selectedGroup.length > 0 || !root.isHorizon
                                            height: 22; width: badgeCat.implicitWidth + 14; radius: 6
                                            color: "#0affffff"; border.width: 1; border.color: "#12ffffff"
                                            Text {
                                                id: badgeCat; anchors.centerIn: parent
                                                text: root.selectedGroup.length > 0 ? root.selectedGroup : ((root.instancesModel && (root.instancesModel.selected_loader || "").toLowerCase() === "vanilla") ? "Vanilla" : "Modpacks")
                                                color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Medium
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.formatPlaytime(root.instancesModel ? root.instancesModel.selected_playtime * 60 : 0)
                                            color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.instancesModel ? root.instancesModel.selected_name : ""
                                        color: "#f4f6f9"
                                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                        font.pixelSize: 25
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Row {
                                        spacing: 7
                                        Icon {
                                            width: 13; height: 13; name: "clock"
                                            color: root.isPlayingSelected ? "#34d399" : (root.theme ? root.theme.accent : "#10b981")
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.isPlayingSelected ? (root.theme ? root.theme.tr("session_running") : "En partida") : (root.theme ? root.theme.tr("ready_to_play") : "Listo para jugar")
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Medium
                                        }
                                    }
                                }
                            }

                            // Botón Play difuminado suave + acciones de instancia
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8

                                Item {
                                    implicitWidth: desktopHeroPlayBtn.implicitWidth
                                    implicitHeight: desktopHeroPlayBtn.implicitHeight

                                    SoftGlow {
                                        anchors.fill: desktopHeroPlayBtn
                                        radius: 12
                                        shadowOnly: false
                                        glowColor: root.theme ? root.theme.accent : "#10b981"
                                        glowOpacity: 0.16
                                        blurMax: 34
                                        blurAmount: 1.0
                                        spread: 4
                                    }

                                    GhostButton {
                                        id: desktopHeroPlayBtn
                                        theme: root.theme
                                        variant: "primary"
                                        buttonHeight: 40
                                        cornerRadius: 11
                                        pixelSize: 13
                                        horizontalPadding: 22
                                        iconName: (root.isBusySelectedHero || root.isPlayingSelected) ? "loader" : "play"
                                        iconFilled: !root.isPlayingSelected && !root.isBusySelectedHero
                                        spinning: root.isBusySelectedHero || root.isPlayingSelected
                                        text: root.isPlayingSelected ? (root.theme ? root.theme.tr("in_game_caps") : "EN PARTIDA") : ((root.isHorizon && root.isPreparingHorizon) ? (root.theme ? root.theme.tr("preparing_caps") : "PREPARANDO...") : ((root.isLaunchingSelected || root.isLaunchingAny) ? (root.theme ? root.theme.tr("starting_game") : "INICIANDO...") : (root.theme ? root.theme.tr("play_now") : "JUGAR AHORA")))
                                        onClicked: {
                                            if (!root.controller || !root.instancesModel) return
                                            if (!root.isPlayingSelected && !root.isBusySelectedHero) {
                                                var c = desktopHeroPlayBtn.mapToItem(root, desktopHeroPlayBtn.width * 0.5, desktopHeroPlayBtn.height * 0.5)
                                                root.heroPlayBoom(c.x, c.y)
                                                root.controller.launch_instance(root.instancesModel.selected_id)
                                            }
                                        }
                                    }
                                }

                                GhostButton { theme: root.theme; buttonHeight: 40; iconName: "package"; text: root.theme ? root.theme.tr("mods_manager") : "Gestor de Mods"; onClicked: root.openModsTab() }
                                GhostButton { theme: root.theme; buttonHeight: 40; iconName: "sliders"; text: root.theme ? root.theme.tr("instance_settings") : "Ajustes de la Instancia"; onClicked: root.openInstanceSettings("general") }
                                GhostButton { theme: root.theme; buttonHeight: 40; iconName: "terminal"; text: root.theme ? root.theme.tr("console") : "Consola"; onClicked: root.openLogsModal("") }

                                Item {
                                    width: moreActionsBtn.implicitWidth; height: 40
                                    GhostButton {
                                        id: moreActionsBtn
                                        theme: root.theme
                                        compact: true
                                        buttonHeight: 40
                                        iconName: "more"
                                        tooltipText: root.theme ? root.theme.tr("inst_more_actions") : ""
                                        onClicked: root.exportMenuOpen = !root.exportMenuOpen
                                    }
                                    Popup {
                                        visible: root.exportMenuOpen
                                        onClosed: root.exportMenuOpen = false
                                        width: Math.max(236, Math.ceil(heroMoreCol.implicitWidth) + 22)
                                        y: 44; padding: 6
                                        enter: Transition {
                                            ParallelAnimation {
                                                NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                                                NumberAnimation { property: "scale"; from: 0.95; to: 1.0; duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                                            }
                                        }
                                        background: Rectangle { radius: 12; color: root.theme ? root.theme.bgElevated : "#1d222c"; border.width: 1; border.color: root.theme ? root.theme.borderStrong : "#1fffffff" }
                                        contentItem: ColumnLayout {
                                            id: heroMoreCol
                                            spacing: 2
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 30; iconName: "folder"; text: root.theme ? root.theme.tr("open_folder") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.open_instance_folder(root.instancesModel.selected_id) } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 30; iconName: "image"; text: root.theme ? root.theme.tr("open_screenshots_btn") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.open_screenshots_folder(root.instancesModel.selected_id) } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 30; iconName: "copy"; text: root.theme ? root.theme.tr("duplicate_label") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.duplicate_instance_by_id(root.instancesModel.selected_id) } }
                                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.topMargin: 3; Layout.bottomMargin: 3; color: "#18ffffff" }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "zap"; text: root.theme ? root.theme.tr("preset_fps_btn") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.apply_fps_preset(root.instancesModel.selected_id, "competitive_fps") } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "sparkles"; text: root.theme ? root.theme.tr("preset_shaders_btn") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.apply_fps_preset(root.instancesModel.selected_id, "shaders_ready") } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "video"; text: root.theme ? root.theme.tr("creator_mode_btn") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.toggle_creator_mode(root.instancesModel.selected_id) } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "copy"; text: root.theme ? root.theme.tr("copy_modlist_btn") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) { modlistCopyHelper.text = root.controller.export_modlist_markdown(root.instancesModel.selected_id); modlistCopyHelper.selectAll(); modlistCopyHelper.copy() } } }
                                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.topMargin: 3; Layout.bottomMargin: 3; color: "#18ffffff" }
                                            Text { Layout.leftMargin: 10; Layout.bottomMargin: 2; text: root.theme ? root.theme.tr("export_submenu_label") : ""; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Medium }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "share"; text: root.theme ? root.theme.tr("export_mrpack") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.export_instance_async(root.instancesModel.selected_id, "mrpack") } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "share"; text: root.theme ? root.theme.tr("export_prism") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.export_instance_async(root.instancesModel.selected_id, "prism") } }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 28; iconName: "share"; text: root.theme ? root.theme.tr("export_curseforge") : ""; onClicked: { root.exportMenuOpen = false; if (root.controller && root.instancesModel) root.controller.export_instance_async(root.instancesModel.selected_id, "curseforge") } }
                                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.topMargin: 3; Layout.bottomMargin: 3; color: "#18ffffff" }
                                            GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "danger"; buttonHeight: 30; iconName: "trash"; text: root.theme ? root.theme.tr("delete_label") : ""; onClicked: { root.exportMenuOpen = false; if (root.instancesModel) root.requestDeleteInstance(root.instancesModel.selected_id, root.instancesModel.selected_name) } }
                                        }
                                    }
                                }
                            }
                        }

                        // Personaje 3D protagonista a la derecha del Hero (mucho más grande y sin caja)
                        ColumnLayout {
                            visible: detailCol.width >= 540
                            Layout.preferredWidth: 162
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 4

                            Item {
                                Layout.preferredWidth: 162
                                Layout.preferredHeight: 196

                                Canvas {
                                    anchors.centerIn: parent
                                    width: 176
                                    height: 176
                                    property color accentCol: root.theme ? root.theme.accent : "#10b981"
                                    onAccentColChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.reset()
                                        var g = ctx.createRadialGradient(88, 102, 4, 88, 102, 82)
                                        var c = Qt.color(accentCol)
                                        g.addColorStop(0.0, Qt.rgba(c.r, c.g, c.b, 0.22))
                                        g.addColorStop(0.55, Qt.rgba(c.r, c.g, c.b, 0.05))
                                        g.addColorStop(1.0, "transparent")
                                        ctx.fillStyle = g
                                        ctx.fillRect(0, 0, 176, 176)
                                    }
                                }

                                SkinViewer3D {
                                    anchors.fill: parent
                                    theme: root.theme
                                    skinUrl: root.controller ? root.controller.active_account_skin : ""
                                    slim: root.controller ? (root.controller.active_account_model === "slim") : false
                                }
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 6
                                Text {
                                    text: root.controller ? root.controller.active_account_name : "GhostPlayer"
                                    color: "#f4f6f9"
                                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                                Icon {
                                    visible: root.controller && root.controller.active_account_type === "Microsoft"
                                    width: 12; height: 12; size: 12
                                    name: "microsoft"
                                    color: "#ffffff"
                                }
                                Text {
                                    visible: !root.controller || root.controller.active_account_type !== "Microsoft"
                                    text: root.controller ? root.controller.active_account_type : "Offline"
                                    color: "#6b7280"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }

                    // Barra de lanzamiento / descarga JDK / preparación Horizon
                    Rectangle {
                        visible: root.isLaunchingAny || root.isWorkingJavaOrHorizon
                        Layout.fillWidth: true
                        Layout.preferredHeight: 54
                        radius: 12
                        color: root.theme ? root.theme.glassCardBg : "#0affffff"
                        border.width: 1
                        border.color: root.theme ? root.theme.accentBorder : "#4410b981"

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                            GhosttyMascot { theme: root.theme; size: "sm"; mood: "launching"; showFrame: false }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 5
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { Layout.fillWidth: true; text: root.controller ? root.controller.launch_status : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; elide: Text.ElideRight }
                                    Text { text: (root.controller ? root.controller.launch_progress : 0) + "%"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 12; font.weight: Font.Medium }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 2.5; color: "#1affffff"
                                    Rectangle {
                                        width: parent.width * Math.min(1.0, Math.max(0.04, (root.controller ? root.controller.launch_progress : 0) / 100.0))
                                        height: parent.height; radius: 2.5; color: root.theme ? root.theme.accent : "#10b981"
                                        Behavior on width { NumberAnimation { duration: 150 } }
                                    }
                                }
                            }
                        }
                    }

                    // Tira de telemetría plana (4 columnas tipográficas, cero tarjetas)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: root.theme ? root.theme.borderHairline : "#0fffffff"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.topMargin: 10
                            spacing: 0

                            Repeater {
                                model: [
                                    { label: "LOADER", value: root.instancesModel ? (root.instancesModel.selected_loader.toUpperCase() + " " + root.instancesModel.selected_version) : "VANILLA" },
                                    { label: "RAM", value: root.instancesModel ? ((root.instancesModel.selected_ram_mb / 1024).toFixed(1) + " GB") : "4.0 GB" },
                                    { label: "DISPLAY", value: root.selectedResolutionText },
                                    { label: "PLAYTIME", value: root.formatPlaytime(root.instancesModel ? root.instancesModel.selected_playtime * 60 : 0) }
                                ]
                                delegate: Item {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        visible: index > 0
                                        width: 1
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 2
                                        anchors.bottomMargin: 4
                                        color: root.theme ? root.theme.borderHairline : "#0fffffff"
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: index > 0 ? 16 : 0
                                        anchors.rightMargin: 8
                                        spacing: 3
                                        Text {
                                            text: modelData.label
                                            color: "#6b7280"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 9
                                            font.weight: Font.Medium
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.value
                                            color: "#e2e7ef"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.features: root.theme ? root.theme.tnumFeatures : ({})
                                            font.pixelSize: 12
                                            font.weight: Font.Normal
                                            elide: Text.ElideRight
                                        }
                                        Item { Layout.fillHeight: true }
                                    }
                                }
                            }
                        }
                    }

                    // Acordeón 1: Memoria & JVM (colapsado por defecto para mantener portada limpia)
                    AccordionSection {
                        visible: !root.isHorizon
                        theme: root.theme
                        iconName: "cpu"
                        title: root.theme ? root.theme.tr("mem_java_title") : "Parámetros de Memoria y Máquina Virtual Java"
                        subtitle: root.theme ? root.theme.tr("mem_java_sub") : "Configuración activa de ejecución para este perfil"
                        badge: root.instancesModel ? ((root.instancesModel.selected_ram_mb / 1024).toFixed(1) + "G RAM") : "4.0G"
                        expanded: false

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 18
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                Text { text: root.theme ? root.theme.tr("java_exec") : "EJECUTABLE JAVA"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                Text { Layout.fillWidth: true; text: (root.instancesModel && root.instancesModel.selected_java_path.length > 0) ? root.instancesModel.selected_java_path : (root.theme ? root.theme.tr("java_autodetect") : "java"); color: "#e2e7ef"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                Text { text: root.theme ? root.theme.tr("jvm_args") : "ARGUMENTOS JVM"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                Text { Layout.fillWidth: true; text: (root.instancesModel && root.instancesModel.selected_jvm_args.length > 0) ? root.instancesModel.selected_jvm_args : (root.theme ? root.theme.tr("jvm_default_profile") : "-XX:+UseG1GC"); color: "#e2e7ef"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                Text { text: root.theme ? root.theme.tr("resolution") : "RESOLUCIÓN PANTALLA"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                Text { Layout.fillWidth: true; text: root.selectedResolutionText; color: "#e2e7ef"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; elide: Text.ElideRight }
                            }
                        }
                    }

                    // Acordeón 2: Hooks
                    AccordionSection {
                        visible: !root.isHorizon
                        theme: root.theme
                        iconName: "terminal"
                        title: root.theme ? root.theme.tr("hooks_env_title") : "Comandos Pre / Post Hooks"
                        subtitle: root.theme ? root.theme.tr("hooks_env_sub") : "Comandos previos al inicio y posteriores al cierre"
                        badge: (root.instancesModel && (root.instancesModel.selected_pre_launch.length > 0 || root.instancesModel.selected_post_exit.length > 0)) ? (root.theme ? root.theme.tr("hooks_active") : "Activos") : (root.theme ? root.theme.tr("hooks_zero") : "0 vars")
                        expanded: false

                        RowLayout {
                            Layout.fillWidth: true; spacing: 18
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                Text { text: root.theme ? root.theme.tr("pre_launch_caps") : "PRE-LANZAMIENTO"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                Text { Layout.fillWidth: true; text: (root.instancesModel && root.instancesModel.selected_pre_launch.length > 0) ? root.instancesModel.selected_pre_launch : (root.theme ? root.theme.tr("none_label") : "Ninguno"); color: "#e2e7ef"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                Text { text: root.theme ? root.theme.tr("post_exit_caps") : "POST-CIERRE"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                Text { Layout.fillWidth: true; text: (root.instancesModel && root.instancesModel.selected_post_exit.length > 0) ? root.instancesModel.selected_post_exit : (root.theme ? root.theme.tr("none_label") : "Ninguno"); color: "#e2e7ef"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                        }
                    }

                    // Horizon Rust: sección editorial unificada (métricas + últimas 3 releases en lista limpia sin cajas)
                    AccordionSection {
                        visible: root.isHorizon
                        theme: root.theme
                        iconName: "cpu"
                        title: root.theme ? root.theme.tr("horizon_hero_title") : "Motor Nativo Horizon Rust"
                        subtitle: root.theme ? root.theme.tr("horizon_hero_sub") : "Runtime nativo compilado en Rust para Minecraft sin máquina virtual Java"
                        badge: {
                            if (!root.horizonStatus) return "..."
                            if (root.horizonStatus.ready_state === "ready" && !root.horizonStatus.update_available)
                                return root.theme ? root.theme.tr("horizon_ready") : "Listo"
                            if (root.horizonStatus.update_available)
                                return root.theme ? root.theme.tr("horizon_update_avail") : "Actualización disponible"
                            return root.theme ? root.theme.tr("horizon_setup") : "Configurar"
                        }
                        expanded: true

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                    Text { text: root.theme ? root.theme.tr("horizon_target_mc") : "MINECRAFT OBJETIVO"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.horizonStatus ? ("Minecraft " + (root.horizonStatus.target_mc_version || "26.3")) : "—"
                                        color: "#e2e7ef"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideRight
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                    Text { text: root.theme ? root.theme.tr("horizon_release_label") : "RELEASE ACTIVO"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                    Text {
                                        Layout.fillWidth: true
                                        text: root.horizonStatus ? (root.horizonStatus.release_tag + (root.horizonStatus.published_at ? (" · " + root.formatReleaseDate(root.horizonStatus.published_at)) : "")) : "—"
                                        color: "#e2e7ef"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideRight
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 4
                                    Text { text: root.theme ? root.theme.tr("horizon_jdk_label") : "JDK REQUERIDO"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            if (!root.horizonStatus) return "JDK 25+"
                                            if (root.horizonStatus.java_installed_path) return root.horizonStatus.java_installed_path
                                            return root.theme ? root.theme.trFmt("horizon_jdk_missing", root.horizonStatus.required_java_major || 25) : ("JDK " + (root.horizonStatus.required_java_major || 25) + "+")
                                        }
                                        color: (root.horizonStatus && root.horizonStatus.java_installed_path) ? "#e2e7ef" : "#fbbf24"
                                        font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 11; elide: Text.ElideMiddle
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                GhostButton {
                                    theme: root.theme
                                    buttonHeight: 30
                                    cornerRadius: 8
                                    pixelSize: 11
                                    iconName: "refresh"
                                    text: root.theme ? root.theme.tr("horizon_check_github") : "Actualizar estado"
                                    onClicked: if (root.controller) root.controller.fetch_horizon_status()
                                }
                                GhostButton {
                                    theme: root.theme
                                    variant: "accent_subtle"
                                    buttonHeight: 30
                                    cornerRadius: 8
                                    pixelSize: 11
                                    iconName: "download"
                                    enabledButton: !root.isPreparingHorizon
                                    text: root.theme ? root.theme.tr("adv_horizon_reinstall") : "Actualizar / Reparar Horizon"
                                    onClicked: if (root.controller) root.controller.prepare_horizon_runtime(true, true)
                                }
                                Item { Layout.fillWidth: true }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: root.theme ? root.theme.borderHairline : "#12ffffff"
                            }

                            Text {
                                text: (root.theme ? root.theme.tr("horizon_releases_title") : "ÚLTIMOS RELEASES EN GITHUB").toUpperCase()
                                color: "#6b7280"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }

                            Text {
                                visible: root.horizonReleases.length === 0
                                Layout.fillWidth: true
                                text: root.theme ? root.theme.tr("horizon_releases_empty") : "Consultando releases recientes de horizon-rust/horizon..."
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                            }

                            ColumnLayout {
                                visible: root.horizonReleases.length > 0
                                Layout.fillWidth: true
                                spacing: 0

                                Repeater {
                                    model: root.horizonReleases.slice(0, 3)
                                    delegate: Item {
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        implicitHeight: relRowCol.implicitHeight + 14

                                        Rectangle {
                                            visible: index > 0
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 1
                                            color: "#0fffffff"
                                        }

                                        ColumnLayout {
                                            id: relRowCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 3

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                Text {
                                                    text: modelData.tag_name || ""
                                                    color: root.theme ? root.theme.accentHover : "#34d399"
                                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                                    font.pixelSize: 11
                                                    font.weight: Font.Bold
                                                }

                                                Text {
                                                    visible: !!(modelData.title && modelData.title !== modelData.tag_name)
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    text: "·  " + (modelData.title || "")
                                                    color: "#e2e7ef"
                                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    elide: Text.ElideRight
                                                }

                                                Item {
                                                    visible: !(modelData.title && modelData.title !== modelData.tag_name)
                                                    Layout.fillWidth: true
                                                }

                                                Text {
                                                    visible: !!(modelData.published_at && modelData.published_at.length >= 10)
                                                    text: root.formatReleaseDate(modelData.published_at)
                                                    color: "#6b7280"
                                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                                    font.features: root.theme ? root.theme.tnumFeatures : ({})
                                                    font.pixelSize: 10
                                                }

                                                GhostButton {
                                                    visible: !!(modelData.html_url && modelData.html_url.length > 0)
                                                    theme: root.theme
                                                    variant: "subtle"
                                                    compact: true
                                                    buttonHeight: 22
                                                    cornerRadius: 6
                                                    pixelSize: 10
                                                    iconName: "external-link"
                                                    tooltipText: root.theme ? root.theme.tr("horizon_open_release") : "Ver release"
                                                    onClicked: if (root.controller) root.controller.open_external_url(modelData.html_url)
                                                }
                                            }

                                            Text {
                                                visible: !!(modelData.summary && modelData.summary.length > 0)
                                                Layout.fillWidth: true
                                                text: modelData.summary || ""
                                                color: "#9ca3af"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 11
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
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
    }
}
