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
    property bool showImportBar: false
    property string selectedMrpackUrl: ""
    property string customMrpackName: ""
    property bool showNewGroupInput: false
    property string newGroupName: ""
    property var customGroups: []
    property bool showExportMenu: false
    property bool javaAccordionOpen: true
    property bool hooksAccordionOpen: false

    readonly property var allInstances: {
        try {
            return JSON.parse(instancesModel ? instancesModel.all_instances_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var groupTabs: {
        var base = [
            { id: "all", label: (theme && theme.language === "en") ? "All" : "Todos", custom: false },
            { id: "favorites", label: (theme && theme.language === "en") ? "Favorites" : "Favoritos", custom: false },
            { id: "modpacks", label: "Modpacks", custom: false },
            { id: "vanilla", label: "Vanilla", custom: false }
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

        // LEFT COLUMN: 340px Sidebar
        Item {
            Layout.preferredWidth: 340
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
                        color: "#0dffffff"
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
                                placeholderText: (root.theme && root.theme.language === "en") ? "Search instance..." : "Buscar estancia..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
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
                            text: (root.theme && root.theme.language === "en") ? "Import .mrpack / .zip" : "Importar archivo .mrpack / .zip"
                            color: "#e5e7eb"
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
                                        : "Seleccionar archivo..."
                                    color: root.selectedMrpackUrl.length > 0 ? "#f3f4f6" : "#9ca3af"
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
                                    text: "Importar"
                                    color: "#ffffff"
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

                // Group Filter Pills Bar
                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    height: 30
                    contentWidth: groupRow.implicitWidth
                    contentHeight: 30
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: groupRow
                        height: 30
                        spacing: 6

                        Repeater {
                            model: root.groupTabs
                            delegate: Rectangle {
                                height: 24
                                width: pillInner.implicitWidth + 16
                                anchors.verticalCenter: parent.verticalCenter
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
                            height: 26
                            width: addGrpRow.implicitWidth + 16
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 8
                            color: addGrpArea.containsMouse ? "#1affffff" : "#0bffffff"
                            border.width: 1
                            border.color: "#1fffffff"

                            Row {
                                id: addGrpRow
                                anchors.centerIn: parent
                                spacing: 4
                                Icon { width: 10; height: 10; name: "plus"; color: "#9ca3af"; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: (root.theme && root.theme.language === "en") ? "Group" : "Grupo"
                                    color: "#9ca3af"
                                    font.pixelSize: 11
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
                            height: 26
                            width: 120
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 8
                            color: "#14ffffff"
                            border.width: 1
                            border.color: root.theme ? root.theme.accent : "#10b981"

                            TextField {
                                anchors.fill: parent
                                placeholderText: "Nombre..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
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
                }

                // Instances List
                ListView {
                    id: instListView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    model: root.filteredInstances

                    move: Transition {
                        NumberAnimation { properties: "y"; duration: 150; easing.type: Easing.OutCubic }
                    }
                    displaced: Transition {
                        NumberAnimation { properties: "y"; duration: 150; easing.type: Easing.OutCubic }
                    }

                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        acceptedButtons: Qt.RightButton
                        onClicked: function(mouse) {
                            var pt = mapToItem(root, mouse.x, mouse.y)
                            root.requestContextMenu(pt.x, pt.y, "empty", "GhosttyLauncher", "", false, false, "")
                        }
                    }

                    delegate: Rectangle {
                        id: instCardItem
                        width: instListView.width
                        height: 68
                        radius: 14
                        readonly property bool isSelected: root.instancesModel && root.instancesModel.selected_id === modelData.id
                        readonly property bool isRunningThis: root.controller && root.controller.playing_instance_id === modelData.id
                        readonly property bool isDraggingThis: root.draggingId === modelData.id

                        z: isDraggingThis ? 20 : 1
                        scale: isDraggingThis ? 1.03 : 1.0
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        color: isDraggingThis
                            ? (root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#3310b981")
                            : (isSelected
                                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.14) : "#2210b981")
                                : (cardArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1b1f28") : (root.theme ? root.theme.bgSurface : "#14171e")))
                        border.width: isDraggingThis ? 1.5 : 1
                        border.color: isDraggingThis
                            ? (root.theme ? root.theme.accent : "#10b981")
                            : (isSelected
                                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.52) : "#10b981")
                                : (cardArea.containsMouse ? "#26ffffff" : "#14ffffff"))

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 10

                            // Dedicated Individual Drag-to-Reorder Handle
                            Item {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 40
                                width: 20; height: 40

                                Icon {
                                    anchors.centerIn: parent
                                    width: 13
                                    height: 13
                                    name: "grip"
                                    color: isDraggingThis
                                        ? (root.theme ? root.theme.accent : "#10b981")
                                        : (gripMouse.containsMouse || cardArea.containsMouse ? "#9ca3af" : "#4b5563")
                                }

                                MouseArea {
                                    id: gripMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    property real pressStartY: 0
                                    onPressed: function(mouse) {
                                        root.draggingId = modelData.id
                                        pressStartY = mapToItem(instListView, 0, mouse.y).y
                                    }
                                    onPositionChanged: function(mouse) {
                                        if (!pressed || root.draggingId !== modelData.id) return
                                        var curY = mapToItem(instListView, 0, mouse.y).y
                                        var delta = curY - pressStartY
                                        if (Math.abs(delta) >= 42) {
                                            var arr = root.filteredInstances
                                            var curIdx = -1
                                            for (var i = 0; i < arr.length; i++) {
                                                if (arr[i].id === modelData.id) { curIdx = i; break }
                                            }
                                            if (curIdx >= 0) {
                                                var targetIdx = delta > 0 ? Math.min(arr.length - 1, curIdx + 1) : Math.max(0, curIdx - 1)
                                                if (targetIdx !== curIdx && arr[targetIdx] && root.instancesModel) {
                                                    pressStartY = curY
                                                    root.instancesModel.move_instance_to(modelData.id, arr[targetIdx].id)
                                                }
                                            }
                                        }
                                    }
                                    onReleased: root.draggingId = ""
                                    onCanceled: root.draggingId = ""
                                }
                            }

                            Rectangle {
                                width: 44
                                height: 44
                                radius: 10
                                color: "#12ffffff"
                                border.width: 1
                                border.color: "#1fffffff"

                                InstanceIcon {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    iconSource: modelData.icon || "minecraft"
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 3

                                Row {
                                    spacing: 6
                                    Text {
                                        width: Math.min(implicitWidth, 175)
                                        text: modelData.name || "Instancia"
                                        color: "#f3f4f6"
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
                                    spacing: 5
                                    Text {
                                        text: (modelData.loader || "vanilla").toUpperCase()
                                        color: root.theme ? root.theme.accent : "#10b981"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    Text { text: "·"; color: "#6b7280"; font.pixelSize: 10 }
                                    Text {
                                        text: modelData.mc_version || ""
                                        color: "#9ca3af"
                                        font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                        font.pixelSize: 10
                                    }
                                    Text { text: "·"; color: "#6b7280"; font.pixelSize: 10 }
                                    Text {
                                        text: (((modelData.memory_max_mb || 4096) / 1024).toFixed(0)) + " GB"
                                        color: "#9ca3af"
                                        font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
                            anchors.leftMargin: 34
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

        // RIGHT COLUMN: Hero Banner + Action Toolbar + Accordions
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 18
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderSubtle : "#1affffff"
            clip: true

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
                        caption: "Crea o selecciona una estancia para comenzar"
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 40
                        width: 180
                        radius: 12
                        color: root.theme ? root.theme.accent : "#10b981"
                        Text {
                            anchors.centerIn: parent
                            text: "+ Crear Primera Estancia"
                            color: "#ffffff"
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

                // Top Hero Banner (height: 248)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 248
                    clip: true

                    HeroMovingCanvas {
                        anchors.fill: parent
                        theme: root.theme
                        iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                        active: !root.heroPaused && !(root.controller && root.controller.playing_instance_id.length > 0)
                    }

                    // Seamless Vertical Fade into bgSurface (replaces hard 1px line)
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.65; color: root.theme ? root.theme.rgba(root.theme.bgSurface, 0.72) : "#b814171e" }
                            GradientStop { position: 1.0; color: root.theme ? root.theme.bgSurface : "#14171e" }
                        }
                    }

                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 24
                        spacing: 20

                        Rectangle {
                            Layout.preferredWidth: 80
                            Layout.preferredHeight: 80
                            width: 80
                            height: 80
                            radius: 18
                            color: "#33000000"
                            border.width: 1
                            border.color: "#29ffffff"

                            InstanceIcon {
                                anchors.fill: parent
                                anchors.margins: 10
                                iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Row {
                                spacing: 8

                                Rectangle {
                                    height: 22
                                    width: loaderBadgeText.implicitWidth + 16
                                    radius: 6
                                    color: root.theme ? root.theme.rgba(root.theme.accent, 0.20) : "#2210b981"
                                    border.width: 1
                                    border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#10b981"

                                    Text {
                                        id: loaderBadgeText
                                        anchors.centerIn: parent
                                        text: root.instancesModel
                                            ? (root.instancesModel.selected_loader.toUpperCase() + " · " + root.instancesModel.selected_version)
                                            : ""
                                        color: "#f3f4f6"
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
                                            ? ((root.instancesModel.selected_playtime / 60.0).toFixed(1) + ((root.theme && root.theme.language === "en") ? " h played" : " h jugadas"))
                                            : "0.0 h"
                                        color: "#d1d5db"
                                        font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                        font.pixelSize: 10
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.instancesModel ? root.instancesModel.selected_name : ""
                                color: "#ffffff"
                                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                                font.pixelSize: 30
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Row {
                                spacing: 8
                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: root.isCurrentPlaying ? "#10b981" : (root.theme ? root.theme.accent : "#10b981")
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (root.controller && root.controller.is_launching)
                                        ? root.controller.launch_status
                                        : (root.isCurrentPlaying
                                            ? ((root.theme && root.theme.language === "en") ? "Session running" : "Sesión en ejecución")
                                            : ((root.theme && root.theme.language === "en") ? "Ready to play" : "Listo para jugar"))
                                    color: "#d1d5db"
                                    font.pixelSize: 12
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.instancesModel
                                        ? ("· RAM: " + (root.instancesModel.selected_ram_mb / 1024.0).toFixed(1) + " GB · " +
                                           root.instancesModel.selected_res_width + "×" + root.instancesModel.selected_res_height)
                                        : ""
                                    color: "#9ca3af"
                                    font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // Primary JUGAR / DETENER Button
                        Rectangle {
                            Layout.preferredWidth: playBtnRow.implicitWidth + 48
                            Layout.preferredHeight: 50
                            width: playBtnRow.implicitWidth + 48
                            height: 50
                            radius: 14
                            color: root.isCurrentPlaying
                                ? "#ef4444"
                                : (playBtnArea.containsMouse
                                    ? (root.theme ? root.theme.accentHover : "#34d399")
                                    : (root.theme ? root.theme.accent : "#10b981"))
                            scale: playBtnArea.pressed ? 0.96 : (playBtnArea.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }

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
                                        ? ((root.theme && root.theme.language === "en") ? "STOP" : "DETENER")
                                        : ((root.controller && root.controller.is_launching)
                                            ? ((root.theme && root.theme.language === "en") ? "STARTING..." : "INICIANDO...")
                                            : ((root.theme && root.theme.language === "en") ? "PLAY NOW" : "JUGAR AHORA"))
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

                        // Action Buttons Bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    { id: "mods", label: (root.theme && root.theme.language === "en") ? "Mods Manager" : "Gestor de Mods", icon: "package" },
                                    { id: "settings", label: (root.theme && root.theme.language === "en") ? "Instance Settings" : "Ajustes de Estancia", icon: "sliders" },
                                    { id: "folder", label: (root.theme && root.theme.language === "en") ? "Open Folder" : "Abrir Carpeta", icon: "folder" },
                                    { id: "logs", label: (root.theme && root.theme.language === "en") ? "Console" : "Consola", icon: "terminal" }
                                ]
                                delegate: Rectangle {
                                    height: 36
                                    width: actRow.implicitWidth + 24
                                    radius: 10
                                    color: actArea.containsMouse ? "#1affffff" : "#0bffffff"
                                    border.width: 1
                                    border.color: actArea.containsMouse ? "#29ffffff" : "#1affffff"

                                    Row {
                                        id: actRow
                                        anchors.centerIn: parent
                                        spacing: 7
                                        Icon {
                                            width: 14; height: 14; name: modelData.icon
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: modelData.label
                                            color: "#e5e7eb"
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
                                    width: expRow.implicitWidth + 24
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
                                            text: (root.theme && root.theme.language === "en") ? "Export" : "Exportar"
                                            color: "#e5e7eb"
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

                            Item { Layout.fillWidth: true }

                            // Delete button
                            Rectangle {
                                height: 36
                                width: delRow.implicitWidth + 24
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
                                        text: (root.theme && root.theme.language === "en") ? "Delete" : "Eliminar"
                                        color: "#fca5a5"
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
                                            text: (root.theme && root.theme.language === "en") ? "Memory & Java Allocation" : "Asignación de Memoria y Java"
                                            color: "#f3f4f6"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            text: (root.theme && root.theme.language === "en") ? "Active JVM parameters for this instance" : "Parámetros de la máquina virtual activos para esta estancia"
                                            color: "#9ca3af"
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
                                            font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
                                            title: (root.theme && root.theme.language === "en") ? "JAVA EXECUTABLE" : "EJECUTABLE JAVA",
                                            val: (root.instancesModel && root.instancesModel.selected_java_path.length > 0)
                                                ? root.instancesModel.selected_java_path
                                                : ((root.theme && root.theme.language === "en") ? "Auto-detected by version" : "Autodetectado según versión")
                                        },
                                        {
                                            title: (root.theme && root.theme.language === "en") ? "JVM ARGUMENTS" : "ARGUMENTOS JVM",
                                            val: (root.instancesModel && root.instancesModel.selected_jvm_args.length > 0)
                                                ? root.instancesModel.selected_jvm_args
                                                : "-XX:+UseG1GC (Perfil predeterminado)"
                                        },
                                        {
                                            title: (root.theme && root.theme.language === "en") ? "RESOLUTION" : "RESOLUCIÓN",
                                            val: root.instancesModel
                                                ? (root.instancesModel.selected_res_width + " × " + root.instancesModel.selected_res_height +
                                                   (root.instancesModel.selected_fullscreen ? " · Fullscreen" : ""))
                                                : "854 × 480"
                                        }
                                    ]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        height: 58
                                        radius: 10
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: "#1affffff"

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 4
                                            Text {
                                                text: modelData.title
                                                color: "#9ca3af"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            Text {
                                                width: parent.width
                                                text: modelData.val
                                                color: "#e5e7eb"
                                                font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
                                            text: (root.theme && root.theme.language === "en") ? "Execution Hooks & Environment" : "Hooks de Ejecución y Entorno"
                                            color: "#f3f4f6"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            text: (root.theme && root.theme.language === "en") ? "Pre-launch and post-exit scripts" : "Comandos previos al inicio y posteriores al cierre"
                                            color: "#9ca3af"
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
                                            title: "PRE-LANZAMIENTO",
                                            val: (root.instancesModel && root.instancesModel.selected_pre_launch.length > 0)
                                                ? root.instancesModel.selected_pre_launch
                                                : "Ninguno"
                                        },
                                        {
                                            title: "POST-CIERRE",
                                            val: (root.instancesModel && root.instancesModel.selected_post_exit.length > 0)
                                                ? root.instancesModel.selected_post_exit
                                                : "Ninguno"
                                        }
                                    ]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        height: 58
                                        radius: 10
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: "#1affffff"

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 4
                                            Text {
                                                text: modelData.title
                                                color: "#9ca3af"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            Text {
                                                width: parent.width
                                                text: modelData.val
                                                color: "#e5e7eb"
                                                font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
