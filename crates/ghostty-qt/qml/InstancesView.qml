import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Item {
    id: root
    property var theme
    property var controller
    property var instancesModel

    signal openCreateInstance()
    signal openInstanceSettings(string initialTab)
    signal openModsTab()
    signal openDiscoverTab()
    signal openLogsModal()
    signal requestContextMenu(real mx, real my, string kind, string name, string meta, bool fav, bool playing, string extraGroup)
    signal requestDeleteInstance(string instanceId, string instanceName)

    property string searchQuery: ""
    property string activeGroup: "all"
    property bool heroPaused: false
    property string draggingId: ""
    property int dragStartIndex: -1
    property int dragHoverIndex: -1
    property real dragOffsetY: 0
    readonly property int dragSlotStride: 76
    property bool showImportBar: false
    property string selectedMrpackUrl: ""
    property string customMrpackName: ""
    property bool showNewGroupInput: false
    property string newGroupName: ""
    property var customGroups: []
    property bool showExportMenu: false
    property bool javaAccordionOpen: true
    property bool hooksAccordionOpen: false

    function resetDragState() {
        draggingId = ""
        dragStartIndex = -1
        dragHoverIndex = -1
        dragOffsetY = 0
    }

    onFilteredInstancesChanged: {
        if (draggingId.length > 0) resetDragState()
    }

    readonly property var allInstances: {
        try {
            return JSON.parse(instancesModel ? instancesModel.all_instances_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var groupTabs: {
        var base = [
            { id: "all", label: root.theme ? root.theme.tr("all") : "Todos", custom: false },
            { id: "favorites", label: root.theme ? root.theme.tr("favorites") : "Favoritos", custom: false },
            { id: "modpacks", label: root.theme ? root.theme.tr("modpacks") : "Modpacks", custom: false },
            { id: "vanilla", label: root.theme ? root.theme.tr("vanilla") : "Vanilla", custom: false }
        ]
        var seen = {}
        for (var i = 0; i < allInstances.length; i++) {
            var g = (allInstances[i].group || "").trim()
            if (g.length > 0 && !seen[g]) {
                seen[g] = true
                base.push({ id: "group:" + g, label: g, rawGroup: g, custom: true })
            }
        }
        for (var j = 0; j < customGroups.length; j++) {
            var cg = customGroups[j]
            if (cg.length > 0 && !seen[cg]) {
                seen[cg] = true
                base.push({ id: "group:" + cg, label: cg, rawGroup: cg, custom: true })
            }
        }
        return base
    }

    readonly property var filteredInstances: {
        var q = searchQuery.trim().toLowerCase()
        var g = activeGroup
        var out = []
        for (var i = 0; i < allInstances.length; i++) {
            var item = allInstances[i]
            if (q.length > 0) {
                var matchName = (item.name || "").toLowerCase().indexOf(q) >= 0
                var matchVer = (item.mc_version || "").toLowerCase().indexOf(q) >= 0
                var matchLoader = (item.loader || "").toLowerCase().indexOf(q) >= 0
                if (!matchName && !matchVer && !matchLoader) continue
            }
            if (g === "favorites" && !item.favorite) continue
            if (g === "vanilla" && (item.loader || "").toLowerCase() !== "vanilla") continue
            if (g === "modpacks" && (item.loader || "").toLowerCase() === "vanilla") continue
            if (g.indexOf("group:") === 0) {
                var targetG = g.substring(6)
                if ((item.group || "") !== targetG) continue
            }
            out.push(item)
        }
        return out
    }

    readonly property bool hasSelection: instancesModel ? (instancesModel.selected_id.length > 0) : false
    readonly property bool isCurrentPlaying: controller && instancesModel
        ? (controller.playing_instance_id === instancesModel.selected_id && controller.playing_instance_id.length > 0)
        : false

    FileDialog {
        id: mrpackFileDialog
        title: "Seleccionar archivo .mrpack o .zip"
        nameFilters: ["Modpacks (*.mrpack *.zip)", "Todos los archivos (*)"]
        onAccepted: {
            root.selectedMrpackUrl = selectedFile.toString()
            root.showImportBar = true
        }
    }

    function triggerImportDialog() {
        mrpackFileDialog.open()
    }

    RowLayout {
        anchors.fill: parent
        spacing: 20

        // LEFT COLUMN: Adaptive Sidebar (255..330px so 115% uiScale keeps generous Hero room)
        Item {
            Layout.preferredWidth: Math.min(330, Math.max(255, Math.round(root.width * 0.27)))
            Layout.fillHeight: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 10

                // Search + Upload button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 10
                        color: root.theme ? root.theme.bgCard : "#161a22"
                        border.width: 1
                        border.color: searchInput.activeFocus
                            ? (root.theme ? root.theme.accent : "#10b981")
                            : "#1fffffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Icon {
                                width: 14; height: 14; name: "search"; color: "#9ca3af"
                            }

                            TextField {
                                id: searchInput
                                Layout.fillWidth: true
                                placeholderText: root.theme ? root.theme.tr("search_instances") : "Buscar estancia..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                background: Item {}
                                onTextChanged: root.searchQuery = text
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        width: 36
                        height: 36
                        radius: 10
                        color: uploadBtnArea.containsMouse
                            ? (root.theme ? root.theme.accentHover : "#34d399")
                            : (root.theme ? root.theme.accent : "#10b981")

                        Icon {
                            anchors.centerIn: parent
                            width: 15; height: 15; name: "upload"
                            color: "#04120b"
                        }

                        MouseArea {
                            id: uploadBtnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showImportBar = !root.showImportBar
                        }
                    }
                }

                // Inline Modpack Import Bar
                Rectangle {
                    visible: root.showImportBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: importCol.implicitHeight + 20
                    height: importCol.implicitHeight + 20
                    radius: 12
                    color: root.theme ? root.theme.bgSurface : "#14171e"
                    border.width: 1
                    border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.35) : "#29ffffff"

                    ColumnLayout {
                        id: importCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Text {
                            text: root.theme ? root.theme.tr("import_mrpack_title") : "Importar archivo .mrpack / .zip"
                            color: "#e5e7eb"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            font.bold: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                height: 30
                                radius: 8
                                color: "#12ffffff"
                                border.width: 1
                                border.color: "#22ffffff"

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: 8
                                    text: root.selectedMrpackUrl.length > 0
                                        ? root.selectedMrpackUrl.split("/").pop()
                                        : (root.theme ? root.theme.tr("select_file") : "Seleccionar archivo...")
                                    color: root.selectedMrpackUrl.length > 0 ? "#f3f4f6" : "#9ca3af"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                    elide: Text.ElideMiddle
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mrpackFileDialog.open()
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 30
                                Layout.preferredWidth: 78
                                height: 30
                                width: 78
                                radius: 8
                                opacity: root.selectedMrpackUrl.length > 0 ? 1.0 : 0.45
                                color: root.theme ? root.theme.accent : "#10b981"

                                Text {
                                    anchors.centerIn: parent
                                    text: root.theme ? root.theme.tr("import_btn") : "Importar"
                                    color: "#ffffff"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.selectedMrpackUrl.length > 0
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.controller) {
                                            root.controller.import_mrpack_async(root.selectedMrpackUrl, root.customMrpackName)
                                        }
                                        root.showImportBar = false
                                        root.selectedMrpackUrl = ""
                                    }
                                }
                            }
                        }
                    }
                }

                // Group Filter Pills Bar (Flow wraps cleanly under 115% uiScale without clipping + Grupo)
                Flow {
                    id: groupRow
                    Layout.fillWidth: true
                    Layout.preferredHeight: implicitHeight
                    spacing: 6

                    Repeater {
                        model: root.groupTabs
                        delegate: Rectangle {
                            height: 24
                            width: pillInner.implicitWidth + 16
                            radius: 12
                            readonly property bool isActive: root.activeGroup === modelData.id
                            color: isActive
                                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.16) : "#2210b981")
                                : (grpArea.containsMouse ? "#1affffff" : "#0bffffff")
                            border.width: 1
                            border.color: isActive
                                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.65) : "#10b981")
                                : "#1fffffff"

                            Row {
                                id: pillInner
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: modelData.label.toUpperCase()
                                    color: parent.parent.isActive ? (root.theme ? root.theme.accent : "#10b981") : "#d1d5db"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: grpArea
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton && modelData.custom) {
                                        var pt = mapToItem(root, mouse.x, mouse.y)
                                        root.requestContextMenu(pt.x, pt.y, "group", modelData.rawGroup, "", false, false, modelData.rawGroup)
                                    } else {
                                        root.activeGroup = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // + Grupo inline creator
                    Rectangle {
                        visible: !root.showNewGroupInput
                        height: 24
                        width: addGrpRow.implicitWidth + 16
                        radius: 12
                        color: addGrpArea.containsMouse ? "#1affffff" : "#0bffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: addGrpRow
                            anchors.centerIn: parent
                            spacing: 4
                            Icon { width: 10; height: 10; name: "plus"; color: "#9ca3af"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: root.theme ? root.theme.tr("group") : "Grupo"
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: addGrpArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showNewGroupInput = true
                        }
                    }

                    Rectangle {
                        visible: root.showNewGroupInput
                        height: 24
                        width: 120
                        radius: 12
                        color: "#14ffffff"
                        border.width: 1
                        border.color: root.theme ? root.theme.accent : "#10b981"

                        TextField {
                            anchors.fill: parent
                            placeholderText: root.theme ? root.theme.tr("name_placeholder") : "Nombre..."
                            placeholderTextColor: "#6b7280"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            background: Item {}
                            onAccepted: {
                                var clean = text.trim()
                                if (clean.length > 0) {
                                    var next = root.customGroups.slice()
                                    next.push(clean)
                                    root.customGroups = next
                                    root.activeGroup = "group:" + clean
                                }
                                text = ""
                                root.showNewGroupInput = false
                            }
                        }
                    }
                }

                // Instances List (10px horizontal bleed room inside ListView clip so dragging NEVER shows black side bars!)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: -10
                    Layout.rightMargin: -10
                    clip: true

                    GhosttyMascot {
                        visible: root.filteredInstances.length === 0
                        anchors.centerIn: parent
                        theme: root.theme
                        size: "md"
                        mood: "sad"
                        caption: root.theme ? root.theme.tr("instances_empty_group") : "No encontramos estancias con ese filtro."
                    }

                ListView {
                    id: instListView
                    visible: root.filteredInstances.length > 0
                    anchors.fill: parent
                    clip: false
                    spacing: 8
                    interactive: root.draggingId.length === 0
                    model: root.filteredInstances

                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        acceptedButtons: Qt.RightButton
                        onClicked: function(mouse) {
                            var pt = mapToItem(root, mouse.x, mouse.y)
                            root.requestContextMenu(pt.x, pt.y, "empty", "GhosttyLauncher", "", false, false, "")
                        }
                    }

                    delegate: Item {
                        id: instCardSlot
                        width: instListView.width
                        height: 68
                        readonly property bool isSelected: root.instancesModel && root.instancesModel.selected_id === modelData.id
                        readonly property bool isRunningThis: root.controller && root.controller.playing_instance_id === modelData.id
                        readonly property bool isDraggingThis: root.draggingId === modelData.id

                        // Smooth visual displacement for non-dragged cards (never mutates model mid-drag!)
                        readonly property real otherShiftY: {
                            if (root.draggingId.length === 0 || root.dragStartIndex < 0 || root.dragHoverIndex < 0) return 0
                            if (index === root.dragStartIndex) return 0
                            if (root.dragStartIndex < root.dragHoverIndex && index > root.dragStartIndex && index <= root.dragHoverIndex) {
                                return -root.dragSlotStride
                            }
                            if (root.dragStartIndex > root.dragHoverIndex && index >= root.dragHoverIndex && index < root.dragStartIndex) {
                                return root.dragSlotStride
                            }
                            return 0
                        }
                        property real smoothShiftY: otherShiftY
                        Behavior on smoothShiftY {
                            enabled: root.draggingId.length > 0
                            NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] }
                        }
                        transform: Translate {
                            y: isDraggingThis ? root.dragOffsetY : instCardSlot.smoothShiftY
                        }

                        z: isDraggingThis ? 50 : 1

                        // Subtle Gaussian glow/elevation shadow ONLY while dragging (zero black side bars!)
                        SoftGlow {
                            visible: isDraggingThis
                            anchors.fill: instCardItem
                            radius: 14
                            blurMax: 24
                            blurAmount: 0.88
                            glowColor: root.theme ? root.theme.accent : "#10b981"
                            glowOpacity: 0.35
                            scale: instCardItem.scale
                        }

                        Rectangle {
                            id: instCardItem
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            radius: 14
                            layer.enabled: false

                            scale: isDraggingThis ? 1.018 : 1.0
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

                            color: isDraggingThis
                                ? (root.theme ? root.theme.bgElevated : "#1b1f28")
                                : (isSelected
                                    ? (root.theme ? Qt.tint(root.theme.bgSurface, root.theme.rgba(root.theme.accent, 0.20)) : "#142e27")
                                    : (cardArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1b1f28") : (root.theme ? root.theme.bgSurface : "#14171e")))
                            border.width: 1
                            border.color: isDraggingThis
                                ? (root.theme ? root.theme.accent : "#10b981")
                                : (isSelected
                                    ? (root.theme ? root.theme.rgba(root.theme.accent, 0.58) : "#10b981")
                                    : (cardArea.containsMouse ? "#28ffffff" : "#14ffffff"))

                            // Clean inner left accent indicator (zero heavy bars!)
                            Rectangle {
                                visible: isSelected || isDraggingThis
                                width: 3
                                height: parent.height - 22
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                radius: 1.5
                                color: root.theme ? root.theme.accent : "#10b981"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 12
                                spacing: 8

                                // Clean Integrated Tactile Drag-to-Reorder Handle (NO heavy bordered dark box!)
                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 50
                                    width: 28; height: 50
                                    radius: 8
                                    color: isDraggingThis
                                        ? (root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#3810b981")
                                        : (gripMouse.containsMouse ? "#14ffffff" : "transparent")
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Icon {
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        name: "grip"
                                        color: isDraggingThis
                                            ? (root.theme ? root.theme.accent : "#10b981")
                                            : (gripMouse.containsMouse ? "#f3f4f6" : (cardArea.containsMouse ? "#d1d5db" : "#8b93a1"))
                                    }

                                    MouseArea {
                                        id: gripMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        property real pressSceneY: 0

                                        function finishDrag(commit) {
                                            var wasDragging = (root.draggingId === modelData.id)
                                            var startIdx = root.dragStartIndex
                                            var hoverIdx = root.dragHoverIndex
                                            root.resetDragState()
                                            if (commit && wasDragging && hoverIdx !== startIdx && hoverIdx >= 0) {
                                                var arr = root.filteredInstances
                                                if (arr[hoverIdx] && root.instancesModel) {
                                                    root.instancesModel.move_instance_to(modelData.id, arr[hoverIdx].id)
                                                }
                                            }
                                        }

                                        onPressed: function(mouse) {
                                            root.dragStartIndex = index
                                            root.dragHoverIndex = index
                                            root.dragOffsetY = 0
                                            root.draggingId = modelData.id
                                            pressSceneY = mapToItem(instListView, 0, mouse.y).y
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (!pressed || root.draggingId !== modelData.id) return
                                            var curY = mapToItem(instListView, 0, mouse.y).y
                                            var rawDelta = curY - pressSceneY
                                            var minDelta = -(root.dragStartIndex * root.dragSlotStride)
                                            var maxDelta = Math.max(0, (root.filteredInstances.length - 1 - root.dragStartIndex) * root.dragSlotStride)
                                            root.dragOffsetY = Math.max(minDelta, Math.min(maxDelta, rawDelta))
                                            var target = Math.round(root.dragStartIndex + root.dragOffsetY / root.dragSlotStride)
                                            root.dragHoverIndex = Math.max(0, Math.min(root.filteredInstances.length - 1, target))
                                        }
                                        onReleased: finishDrag(true)
                                        onCanceled: finishDrag(false)
                                    }
                                }

                                Rectangle {
                                    width: 44
                                    height: 44
                                    radius: 10
                                    color: "#12ffffff"
                                    border.width: 1
                                    border.color: isSelected
                                        ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#5510b981")
                                        : "#1fffffff"

                                    InstanceIcon {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        iconSource: modelData.icon || "minecraft"
                                    }
                                }

                                Column {
                                    id: colMeta
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 3

                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Text {
                                            width: Math.max(0, Math.min(implicitWidth, colMeta.width - (isRunningThis ? 14 : 0)))
                                            text: modelData.name || "Instancia"
                                            color: "#f3f4f6"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 13
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Rectangle {
                                            visible: isRunningThis
                                            width: 7; height: 7; radius: 3.5
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: "#10b981"
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        clip: true
                                        spacing: 5
                                        Text {
                                            text: (modelData.loader || "vanilla").toUpperCase()
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        Text { text: "·"; color: "#6b7280"; font.pixelSize: 10 }
                                        Text {
                                            text: modelData.mc_version || ""
                                            color: "#9ca3af"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.features: root.theme ? root.theme.tnumFeatures : ({})
                                            font.pixelSize: 10
                                        }
                                        Text { text: "·"; color: "#6b7280"; font.pixelSize: 10 }
                                        Text {
                                            text: (((modelData.memory_max_mb || 4096) / 1024).toFixed(0)) + " GB"
                                            color: "#9ca3af"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.features: root.theme ? root.theme.tnumFeatures : ({})
                                            font.pixelSize: 10
                                        }
                                    }
                                }

                                MouseArea {
                                    id: favStarArea
                                    width: 26
                                    height: 26
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.instancesModel) {
                                            root.instancesModel.toggle_favorite_by_id(modelData.id)
                                        }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        width: 15
                                        height: 15
                                        name: "star"
                                        filled: !!modelData.favorite
                                        color: modelData.favorite ? "#f43f5e" : (favStarArea.containsMouse ? "#e5e7eb" : "#6b7280")
                                    }
                                }
                            }

                            MouseArea {
                                id: cardArea
                                anchors.fill: parent
                                anchors.leftMargin: 42
                                anchors.rightMargin: 38
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    if (root.instancesModel) {
                                        root.instancesModel.select_by_id(modelData.id)
                                    }
                                    if (mouse.button === Qt.RightButton) {
                                        var pt = mapToItem(root, mouse.x, mouse.y)
                                        root.requestContextMenu(
                                            pt.x,
                                            pt.y,
                                            "instance",
                                            modelData.name,
                                            (modelData.loader || "").toUpperCase() + " " + (modelData.mc_version || ""),
                                            !!modelData.favorite,
                                            isRunningThis,
                                            ""
                                        )
                                    }
                                }
                                onDoubleClicked: {
                                    if (root.controller) root.controller.launch_instance(modelData.id)
                                }
                            }
                        }
                    }
                }
                }
            }
        }

        // RIGHT COLUMN: Hero Banner + Action Toolbar + Accordions
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 18
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderSubtle : "#1affffff"

            // Outer rounded border drawn ON TOP of child items so Hero canvas never obscures top corners
            Rectangle {
                anchors.fill: parent
                radius: 18
                color: "transparent"
                border.width: 1
                border.color: root.theme ? root.theme.borderSubtle : "#1affffff"
                z: 20
            }

            // Empty state when no instance is selected
            Item {
                visible: !root.hasSelection
                anchors.fill: parent

                Column {
                    anchors.centerIn: parent
                    spacing: 14

                    GhosttyMascot {
                        anchors.horizontalCenter: parent.horizontalCenter
                        theme: root.theme
                        size: "lg"
                        mood: "sleeping"
                        caption: root.theme ? root.theme.tr("instances_empty_title") : "Crea o selecciona una estancia para comenzar"
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 40
                        width: Math.max(180, emptyCreateTxt.implicitWidth + 36)
                        radius: 12
                        color: root.theme ? root.theme.accent : "#10b981"
                        Text {
                            id: emptyCreateTxt
                            anchors.centerIn: parent
                            text: root.theme ? root.theme.tr("create_first_instance") : "+ Crear Primera Estancia"
                            color: "#ffffff"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 13
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openCreateInstance()
                        }
                    }
                }
            }

            ColumnLayout {
                visible: root.hasSelection
                anchors.fill: parent
                spacing: 0

                // Top Hero Banner (HeroMovingCanvas already clips its top corners cleanly to radius 18)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(248, heroContentRow.implicitHeight + 56)
                    clip: true

                    HeroMovingCanvas {
                        anchors.fill: parent
                        theme: root.theme
                        iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                        active: !root.heroPaused && !(root.controller && root.controller.playing_instance_id.length > 0)
                    }

                    // Top specular light hairline along Hero card crown
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 28
                        anchors.rightMargin: 28
                        height: 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: "#44ffffff" }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    RowLayout {
                        id: heroContentRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 24
                        spacing: 18

                        Item {
                            Layout.preferredWidth: 80
                            Layout.preferredHeight: 80
                            width: 80
                            height: 80

                            // True Gaussian bloom glow behind Hero Icon (zero flat concentric rings!)
                            SoftGlow {
                                anchors.fill: parent
                                radius: 18
                                spread: 4
                                blurMax: 38
                                blurAmount: 0.94
                                glowColor: root.theme ? root.theme.accent : "#10b981"
                                glowOpacity: 0.62
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 18
                                color: "#40000000"
                                border.width: 1
                                border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.48) : "#44ffffff"

                                InstanceIcon {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 6

                            Flow {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 8

                                Rectangle {
                                    height: 22
                                    width: loaderBadgeText.implicitWidth + 16
                                    radius: 6
                                    color: root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#2210b981"
                                    border.width: 1
                                    border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.48) : "#10b981"

                                    Text {
                                        id: loaderBadgeText
                                        anchors.centerIn: parent
                                        text: root.instancesModel
                                            ? (root.instancesModel.selected_loader.toUpperCase() + " · " + root.instancesModel.selected_version)
                                            : ""
                                        color: "#f3f4f6"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Rectangle {
                                    visible: root.instancesModel && root.instancesModel.selected_group.length > 0
                                    height: 22
                                    width: grpBadgeText.implicitWidth + 16
                                    radius: 6
                                    color: "#1affffff"
                                    border.width: 1
                                    border.color: "#26ffffff"

                                    Text {
                                        id: grpBadgeText
                                        anchors.centerIn: parent
                                        text: root.instancesModel ? root.instancesModel.selected_group : ""
                                        color: "#d1d5db"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 10
                                    }
                                }

                                Rectangle {
                                    height: 22
                                    width: playBadgeText.implicitWidth + 16
                                    radius: 6
                                    color: "#14ffffff"
                                    border.width: 1
                                    border.color: "#1fffffff"

                                    Text {
                                        id: playBadgeText
                                        anchors.centerIn: parent
                                        text: root.instancesModel
                                            ? ((root.instancesModel.selected_playtime / 60.0).toFixed(1) + (root.theme ? root.theme.tr("hours_played") : " h jugadas"))
                                            : "0.0 h"
                                        color: "#d1d5db"
                                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                                        font.features: root.theme ? root.theme.tnumFeatures : ({})
                                        font.pixelSize: 10
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: root.instancesModel ? root.instancesModel.selected_name : ""
                                color: "#ffffff"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 28
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 8

                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    Layout.alignment: Qt.AlignVCenter
                                    color: root.isCurrentPlaying ? "#10b981" : (root.theme ? root.theme.accent : "#10b981")
                                }
                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: (root.controller && root.controller.is_launching)
                                        ? root.controller.launch_status
                                        : (root.isCurrentPlaying
                                            ? (root.theme ? root.theme.tr("session_running") : "Sesión en ejecución")
                                            : (root.theme ? root.theme.tr("ready_to_play") : "Listo para jugar"))
                                    color: "#d1d5db"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: root.instancesModel
                                        ? ("· RAM: " + (root.instancesModel.selected_ram_mb / 1024.0).toFixed(1) + " GB · " +
                                           root.instancesModel.selected_res_width + "×" + root.instancesModel.selected_res_height)
                                        : ""
                                    color: "#9ca3af"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.features: root.theme ? root.theme.tnumFeatures : ({})
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // Primary JUGAR / DETENER Button + True Gaussian SoftGlow
                        Item {
                            Layout.preferredWidth: playBtnRow.implicitWidth + 44
                            Layout.preferredHeight: 50
                            Layout.alignment: Qt.AlignVCenter

                            SoftGlow {
                                anchors.fill: parent
                                radius: 14
                                spread: 4
                                blurMax: 36
                                blurAmount: 0.94
                                glowColor: root.isCurrentPlaying ? "#ef4444" : (root.theme ? root.theme.accent : "#10b981")
                                glowOpacity: playBtnArea.containsMouse ? 0.78 : 0.50
                                scale: playBtnRect.scale
                            }

                            Rectangle {
                                id: playBtnRect
                                anchors.fill: parent
                                radius: 14
                                clip: true
                                color: root.isCurrentPlaying
                                    ? (playBtnArea.containsMouse ? "#f87171" : "#ef4444")
                                    : (playBtnArea.containsMouse
                                        ? (root.theme ? root.theme.accentHover : "#34d399")
                                        : (root.theme ? root.theme.accent : "#10b981"))
                                border.width: 1
                                border.color: "#44ffffff"
                                scale: playBtnArea.pressed ? 0.96 : (playBtnArea.containsMouse ? 1.02 : 1.0)
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 130
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: [0.16, 1.0, 0.3, 1.0]
                                    }
                                }

                                // Top specular gloss stripe
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.topMargin: 1
                                    height: 1
                                    color: "#66ffffff"
                                }

                                Row {
                                    id: playBtnRow
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Icon {
                                        width: 16; height: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: root.isCurrentPlaying ? "square" : "play"
                                        filled: true
                                        color: "#ffffff"
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.isCurrentPlaying
                                            ? (root.theme ? root.theme.tr("stop_game") : "DETENER")
                                            : ((root.controller && root.controller.is_launching)
                                                ? (root.theme ? root.theme.tr("starting_game") : "INICIANDO...")
                                                : (root.theme ? root.theme.tr("play_now") : "JUGAR AHORA"))
                                        color: "#ffffff"
                                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                        font.pixelSize: 15
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    id: playBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!root.controller || !root.instancesModel) return
                                        if (root.isCurrentPlaying) {
                                            root.controller.stop_instance()
                                        } else {
                                            root.controller.launch_instance(root.instancesModel.selected_id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Body: Action Toolbar + Accordions
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: bodyCol.implicitHeight + 40
                    clip: true

                    ColumnLayout {
                        id: bodyCol
                        width: parent.width - 48
                        x: 24
                        y: 20
                        spacing: 18

                        // Launching / Installing Mascot Activity Card (animated Ghostty during launch or download)
                        Rectangle {
                            visible: root.controller && (root.controller.is_launching || (root.controller.launch_progress > 0 && root.controller.launch_progress < 100))
                            Layout.fillWidth: true
                            Layout.preferredHeight: 68
                            height: 68
                            radius: 14
                            color: root.theme ? root.theme.rgba(root.theme.accent, 0.10) : "#1a10b981"
                            border.width: 1
                            border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.35) : "#5910b981"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 16
                                spacing: 14

                                GhosttyMascot {
                                    theme: root.theme
                                    size: "sm"
                                    showFrame: false
                                    interactive: false
                                    mood: "launching"
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: (root.controller && root.controller.launch_status.length > 0)
                                                ? root.controller.launch_status
                                                : (root.theme ? root.theme.tr("starting_game") : "INICIANDO...")
                                            color: "#f3f4f6"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: (root.controller ? root.controller.launch_progress : 0) + "%"
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 6
                                        radius: 3
                                        color: "#1fffffff"
                                        Rectangle {
                                            width: parent.width * Math.min(1.0, Math.max(0.06, (root.controller ? root.controller.launch_progress : 0) / 100.0))
                                            height: parent.height
                                            radius: 3
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }
                            }
                        }

                        // Action Buttons Bar (Flow wraps gracefully so Delete button is never clipped off-edge!)
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    { id: "mods", label: root.theme ? root.theme.tr("mods_manager") : "Gestor de Mods", icon: "package" },
                                    { id: "settings", label: root.theme ? root.theme.tr("instance_settings") : "Ajustes de Estancia", icon: "sliders" },
                                    { id: "folder", label: root.theme ? root.theme.tr("open_folder") : "Abrir Carpeta", icon: "folder" },
                                    { id: "logs", label: root.theme ? root.theme.tr("console") : "Consola", icon: "terminal" }
                                ]
                                delegate: Rectangle {
                                    height: 36
                                    width: actRow.implicitWidth + 22
                                    radius: 10
                                    color: actArea.containsMouse ? "#1affffff" : "#0bffffff"
                                    border.width: 1
                                    border.color: actArea.containsMouse ? "#29ffffff" : "#1affffff"

                                    Row {
                                        id: actRow
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Icon {
                                            width: 14; height: 14; name: modelData.icon
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: modelData.label
                                            color: "#e5e7eb"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 12
                                            font.bold: true
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: actArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.id === "mods") root.openModsTab()
                                            else if (modelData.id === "settings") root.openInstanceSettings("general")
                                            else if (modelData.id === "folder" && root.controller && root.instancesModel) {
                                                root.controller.open_instance_folder(root.instancesModel.selected_id)
                                            } else if (modelData.id === "logs") root.openLogsModal()
                                        }
                                    }
                                }
                            }

                            // Export Dropdown Button
                            Item {
                                height: 36
                                width: expBtn.width

                                Rectangle {
                                    id: expBtn
                                    height: 36
                                    width: expRow.implicitWidth + 22
                                    radius: 10
                                    color: expArea.containsMouse ? "#1affffff" : "#0bffffff"
                                    border.width: 1
                                    border.color: "#1affffff"

                                    Row {
                                        id: expRow
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Icon { width: 14; height: 14; name: "download"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                                        Text {
                                            text: root.theme ? root.theme.tr("export_label") : "Exportar"
                                            color: "#e5e7eb"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 12
                                            font.bold: true
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Icon { width: 12; height: 12; name: "chevron-down"; color: "#9ca3af"; anchors.verticalCenter: parent.verticalCenter }
                                    }

                                    MouseArea {
                                        id: expArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.showExportMenu = !root.showExportMenu
                                    }
                                }

                                Rectangle {
                                    visible: root.showExportMenu
                                    y: 40
                                    width: 185
                                    height: expMenuCol.implicitHeight + 12
                                    radius: 12
                                    color: root.theme ? root.theme.bgElevated : "#1b1f28"
                                    border.width: 1
                                    border.color: "#29ffffff"
                                    z: 40

                                    Column {
                                        id: expMenuCol
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 2

                                        Repeater {
                                            model: [
                                                { id: "mrpack", label: "Modrinth (.mrpack)" },
                                                { id: "prism", label: "Prism / MultiMC (.zip)" },
                                                { id: "curseforge", label: "CurseForge (.zip)" }
                                            ]
                                            delegate: Rectangle {
                                                width: expMenuCol.width
                                                height: 28
                                                radius: 7
                                                color: expOptArea.containsMouse ? "#1affffff" : "transparent"
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 8
                                                    text: modelData.label
                                                    color: "#e5e7eb"
                                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                    font.pixelSize: 11
                                                }
                                                MouseArea {
                                                    id: expOptArea
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.showExportMenu = false
                                                        if (root.controller && root.instancesModel) {
                                                            root.controller.export_instance_async(root.instancesModel.selected_id, modelData.id)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Delete button
                            Rectangle {
                                height: 36
                                width: delRow.implicitWidth + 22
                                radius: 10
                                color: delArea.containsMouse ? "#26ef4444" : "#0bffffff"
                                border.width: 1
                                border.color: delArea.containsMouse ? "#59ef4444" : "#1affffff"

                                Row {
                                    id: delRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon { width: 14; height: 14; name: "trash"; color: "#f87171"; anchors.verticalCenter: parent.verticalCenter }
                                    Text {
                                        text: root.theme ? root.theme.tr("delete_label") : "Eliminar"
                                        color: "#fca5a5"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 12
                                        font.bold: true
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: delArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.instancesModel) {
                                            root.requestDeleteInstance(root.instancesModel.selected_id, root.instancesModel.selected_name)
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: "#14ffffff" }

                        // Accordion 1: Asignación de Memoria y Java
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.fillWidth: true
                                height: 42
                                radius: 10
                                color: acc1Area.containsMouse ? "#0dffffff" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: root.theme ? root.theme.tr("mem_java_title") : "Asignación de Memoria y Java"
                                            color: "#f3f4f6"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            text: root.theme ? root.theme.tr("mem_java_sub") : "Parámetros de la máquina virtual activos para esta estancia"
                                            color: "#9ca3af"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 11
                                        }
                                    }
                                    Rectangle {
                                        height: 22
                                        width: ramBadge.implicitWidth + 14
                                        radius: 6
                                        color: "#14ffffff"
                                        Text {
                                            id: ramBadge
                                            anchors.centerIn: parent
                                            text: root.instancesModel ? ((root.instancesModel.selected_ram_mb / 1024.0).toFixed(1) + " GB") : "4.0 GB"
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                    Icon {
                                        width: 14; height: 14; name: "chevron-down"; color: "#9ca3af"
                                        rotation: root.javaAccordionOpen ? 180 : 0
                                    }
                                }

                                MouseArea {
                                    id: acc1Area
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.javaAccordionOpen = !root.javaAccordionOpen
                                }
                            }

                            GridLayout {
                                visible: root.javaAccordionOpen
                                Layout.fillWidth: true
                                columns: 3
                                columnSpacing: 12
                                rowSpacing: 12

                                Repeater {
                                    model: [
                                        {
                                            title: root.theme ? root.theme.tr("java_exec") : "EJECUTABLE JAVA",
                                            val: (root.instancesModel && root.instancesModel.selected_java_path.length > 0)
                                                ? root.instancesModel.selected_java_path
                                                : (root.theme ? root.theme.tr("java_autodetect") : "Autodetectado según versión")
                                        },
                                        {
                                            title: root.theme ? root.theme.tr("jvm_args") : "ARGUMENTOS JVM",
                                            val: (root.instancesModel && root.instancesModel.selected_jvm_args.length > 0)
                                                ? root.instancesModel.selected_jvm_args
                                                : (root.theme ? root.theme.tr("jvm_default_profile") : "-XX:+UseG1GC (Perfil predeterminado)")
                                        },
                                        {
                                            title: root.theme ? root.theme.tr("resolution") : "RESOLUCIÓN",
                                            val: root.instancesModel
                                                ? (root.instancesModel.selected_res_width + " × " + root.instancesModel.selected_res_height +
                                                   (root.instancesModel.selected_fullscreen ? (root.theme ? root.theme.tr("fullscreen_badge") : " · Pantalla Completa") : ""))
                                                : "854 × 480"
                                        }
                                    ]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        height: 58
                                        radius: 10
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: "#1affffff"

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 4
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.title
                                                color: "#9ca3af"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 10
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.val
                                                color: "#e5e7eb"
                                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: "#14ffffff" }

                        // Accordion 2: Hooks de Ejecución y Entorno
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.fillWidth: true
                                height: 42
                                radius: 10
                                color: acc2Area.containsMouse ? "#0dffffff" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    Column {
                                        Layout.fillWidth: true
                                        Text {
                                            text: root.theme ? root.theme.tr("hooks_env_title") : "Hooks de Ejecución y Entorno"
                                            color: "#f3f4f6"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            text: root.theme ? root.theme.tr("hooks_env_sub") : "Comandos previos al inicio y posteriores al cierre"
                                            color: "#9ca3af"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 11
                                        }
                                    }
                                    Icon {
                                        width: 14; height: 14; name: "chevron-down"; color: "#9ca3af"
                                        rotation: root.hooksAccordionOpen ? 180 : 0
                                    }
                                }

                                MouseArea {
                                    id: acc2Area
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.hooksAccordionOpen = !root.hooksAccordionOpen
                                }
                            }

                            GridLayout {
                                visible: root.hooksAccordionOpen
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 12

                                Repeater {
                                    model: [
                                        {
                                            title: root.theme ? root.theme.tr("pre_launch_caps") : "PRE-LANZAMIENTO",
                                            val: (root.instancesModel && root.instancesModel.selected_pre_launch.length > 0)
                                                ? root.instancesModel.selected_pre_launch
                                                : (root.theme ? root.theme.tr("none_label") : "Ninguno")
                                        },
                                        {
                                            title: root.theme ? root.theme.tr("post_exit_caps") : "POST-CIERRE",
                                            val: (root.instancesModel && root.instancesModel.selected_post_exit.length > 0)
                                                ? root.instancesModel.selected_post_exit
                                                : (root.theme ? root.theme.tr("none_label") : "Ninguno")
                                        }
                                    ]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        height: 58
                                        radius: 10
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: "#1affffff"

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 4
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.title
                                                color: "#9ca3af"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 10
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.val
                                                color: "#e5e7eb"
                                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                                font.pixelSize: 11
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
