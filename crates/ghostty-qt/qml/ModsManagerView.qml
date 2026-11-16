import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel

    signal openDiscoverTab()
    signal requestContentMenu(real mx, real my, string filename, bool enabled, bool pinned, string updateVer)

    radius: 18
    color: root.theme ? root.theme.bgSurface : "#14171e"
    border.width: 1
    border.color: root.theme ? root.theme.borderSubtle : "#1affffff"
    clip: true

    property string kind: "mods" // "mods" | "resourcepacks" | "shaderpacks"
    property string searchQuery: ""
    property string filterState: "all" // "all" | "enabled" | "disabled"
    property bool showAuditPanel: false

    readonly property var modsList: {
        try {
            return JSON.parse(controller ? controller.mods_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var pinnedList: {
        try {
            return JSON.parse(controller ? controller.pinned_mods_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var updatesReport: {
        try {
            return JSON.parse(controller ? controller.mod_updates_json : "null")
        } catch (e) {
            return null
        }
    }

    readonly property var auditReport: {
        try {
            return JSON.parse(controller ? controller.mod_audit_json : "null")
        } catch (e) {
            return null
        }
    }

    readonly property var updatesByFilename: {
        var map = {}
        if (updatesReport && updatesReport.updates) {
            for (var i = 0; i < updatesReport.updates.length; i++) {
                var u = updatesReport.updates[i]
                map[u.filename] = u
            }
        }
        return map
    }

    readonly property var filteredMods: {
        var q = searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < modsList.length; i++) {
            var m = modsList[i]
            if (q.length > 0 && (m.filename || "").toLowerCase().indexOf(q) < 0) continue
            if (kind === "mods") {
                if (filterState === "enabled" && !m.enabled) continue
                if (filterState === "disabled" && m.enabled) continue
            }
            out.push(m)
        }
        return out
    }

    readonly property int enabledCount: {
        var c = 0
        for (var i = 0; i < modsList.length; i++) if (modsList[i].enabled) c++
        return c
    }

    readonly property real totalMb: {
        var b = 0
        for (var i = 0; i < modsList.length; i++) b += (modsList[i].size || 0)
        return b / (1024 * 1024)
    }

    function reloadContent() {
        if (root.controller && root.instancesModel && root.instancesModel.selected_id.length > 0) {
            root.controller.load_instance_mods(root.instancesModel.selected_id, root.kind)
        }
    }

    onVisibleChanged: if (visible) reloadContent()
    onKindChanged: reloadContent()

    Connections {
        target: root.instancesModel
        function onSelected_idChanged() {
            if (root.visible) root.reloadContent()
        }
    }

    FileDialog {
        id: localModDialog
        title: "Importar archivos locales (.jar / .zip)"
        nameFilters: ["Contenido Minecraft (*.jar *.zip)", "Todos (*)"]
        onAccepted: {
            if (root.controller && root.instancesModel) {
                root.controller.import_local_mods(root.instancesModel.selected_id, selectedFile.toString(), root.kind)
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top Header
        Rectangle {
            Layout.fillWidth: true
            height: 142
            color: "#09ffffff"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                // Instance Info + Counters
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    InstanceIcon {
                        width: 36; height: 36
                        iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                    }

                    Column {
                        Layout.fillWidth: true
                        Text {
                            text: root.instancesModel ? root.instancesModel.selected_name : "Sin estancia seleccionada"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Text {
                            text: root.instancesModel
                                ? (root.instancesModel.selected_loader.toUpperCase() + " · Minecraft " + root.instancesModel.selected_version)
                                : ""
                            color: "#9ca3af"
                            font.pixelSize: 11
                        }
                    }

                    Row {
                        spacing: 18
                        Column {
                            Text { text: "ACTIVOS"; color: "#9ca3af"; font.pixelSize: 9; font.bold: true }
                            Text { text: "" + root.enabledCount; color: "#10b981"; font.family: "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Column {
                            Text { text: "INACTIVOS"; color: "#9ca3af"; font.pixelSize: 9; font.bold: true }
                            Text { text: "" + (root.modsList.length - root.enabledCount); color: "#d1d5db"; font.family: "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Column {
                            Text { text: "TAMAÑO TOTAL"; color: "#9ca3af"; font.pixelSize: 9; font.bold: true }
                            Text { text: root.totalMb.toFixed(1) + " MB"; color: "#f3f4f6"; font.family: "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                    }
                }

                // Content Tabs + Search + Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Kind selector
                    Rectangle {
                        height: 32
                        width: kindRow.implicitWidth + 8
                        radius: 8
                        color: "#0dffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: kindRow
                            anchors.centerIn: parent
                            spacing: 4
                            Repeater {
                                model: [
                                    { id: "mods", label: "Mods (.jar)" },
                                    { id: "resourcepacks", label: "Resource Packs" },
                                    { id: "shaderpacks", label: "Shaders" }
                                ]
                                delegate: Rectangle {
                                    height: 24
                                    width: kTxt.implicitWidth + 16
                                    radius: 6
                                    readonly property bool active: root.kind === modelData.id
                                    color: active ? (root.theme ? root.theme.accent : "#10b981") : "transparent"
                                    Text {
                                        id: kTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: parent.active ? "#ffffff" : "#d1d5db"
                                        font.pixelSize: 11
                                        font.bold: parent.active
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.kind = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Search
                    Rectangle {
                        Layout.preferredWidth: 210
                        height: 32
                        radius: 8
                        color: "#0dffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6
                            Icon { width: 13; height: 13; name: "search"; color: "#9ca3af" }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: "Filtrar archivos..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
                                font.pixelSize: 11
                                background: Item {}
                                onTextChanged: root.searchQuery = text
                            }
                        }
                    }

                    // Filter All/Enabled/Disabled
                    Row {
                        visible: root.kind === "mods"
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "all", label: "Todos" },
                                { id: "enabled", label: "Activos" },
                                { id: "disabled", label: "Inactivos" }
                            ]
                            delegate: Rectangle {
                                height: 28
                                width: fTxt.implicitWidth + 14
                                radius: 6
                                readonly property bool active: root.filterState === modelData.id
                                color: active ? "#1fffffff" : "transparent"
                                Text {
                                    id: fTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: parent.active ? "#ffffff" : "#9ca3af"
                                    font.pixelSize: 11
                                    font.bold: parent.active
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.filterState = modelData.id
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Action Buttons: Auditar, Buscar Actualizaciones, Importar, Carpeta
                    Rectangle {
                        visible: root.kind === "mods"
                        height: 32
                        width: audRow.implicitWidth + 18
                        radius: 8
                        color: audArea.containsMouse ? "#1affffff" : "#0bffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: audRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { width: 13; height: 13; name: "shield"; color: "#f59e0b"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: (root.controller && root.controller.is_auditing_mods) ? "Auditando..." : "Auditar Mods"
                                color: "#e5e7eb"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: audArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showAuditPanel = true
                                if (root.controller && root.instancesModel) {
                                    root.controller.audit_instance_mods(root.instancesModel.selected_id)
                                }
                            }
                        }
                    }

                    Rectangle {
                        height: 32
                        width: chkRow.implicitWidth + 18
                        radius: 8
                        color: chkArea.containsMouse ? "#1affffff" : "#0bffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: chkRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { width: 13; height: 13; name: "refresh"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: (root.controller && root.controller.is_checking_updates) ? "Revisando..." : "Buscar Actualizaciones"
                                color: "#e5e7eb"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: chkArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.check_content_updates(root.instancesModel.selected_id, root.kind)
                                }
                            }
                        }
                    }

                    Rectangle {
                        height: 32
                        width: impRow.implicitWidth + 18
                        radius: 8
                        color: root.theme ? root.theme.accent : "#10b981"

                        Row {
                            id: impRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { width: 13; height: 13; name: "upload"; color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: "Importar"
                                color: "#ffffff"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: localModDialog.open()
                        }
                    }
                }
            }

            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1affffff" }
        }

        // Audit Report Banner
        Rectangle {
            visible: root.showAuditPanel && root.auditReport !== null
            Layout.fillWidth: true
            height: auditCol.implicitHeight + 20
            color: "#14f59e0b"

            ColumnLayout {
                id: auditCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: root.auditReport && root.auditReport.issues && root.auditReport.issues.length === 0
                            ? "Auditoría completada: Sin archivos corruptos, duplicados ni dependencias faltantes."
                            : ("Auditoría de Mods: " + (root.auditReport && root.auditReport.issues ? root.auditReport.issues.length : 0) + " observación(es)")
                        color: "#fef3c7"
                        font.pixelSize: 11
                        font.bold: true
                    }
                    MouseArea {
                        width: 20; height: 20
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showAuditPanel = false
                        Icon { anchors.centerIn: parent; width: 12; height: 12; name: "x"; color: "#fde68a" }
                    }
                }

                Repeater {
                    model: root.auditReport && root.auditReport.issues ? root.auditReport.issues.slice(0, 3) : []
                    delegate: Text {
                        Layout.fillWidth: true
                        text: "• " + modelData.filename + ": " + modelData.detail + " (" + modelData.suggestion + ")"
                        color: "#fde68a"
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // Mods List
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            GhosttyMascot {
                visible: root.filteredMods.length === 0
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "idle"
                caption: "No hay archivos en esta categoría todavía"
            }

            ListView {
                id: modsListView
                visible: root.filteredMods.length > 0
                anchors.fill: parent
                anchors.margins: 16
                spacing: 6
                clip: true
                model: root.filteredMods

                delegate: Rectangle {
                    width: modsListView.width
                    height: 52
                    radius: 12
                    color: modArea.containsMouse ? "#12ffffff" : "#07ffffff"
                    border.width: 1
                    border.color: modArea.containsMouse ? "#24ffffff" : "transparent"

                    readonly property string cleanName: (modelData.filename || "").replace(/(\.disabled)+$/, "")
                    readonly property bool isPinned: root.pinnedList.indexOf(cleanName) >= 0
                    readonly property var updateInfo: root.updatesByFilename[modelData.filename]

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        // Toggle Switch
                        Rectangle {
                            visible: root.kind === "mods"
                            width: 36
                            height: 20
                            radius: 10
                            color: modelData.enabled ? (root.theme ? root.theme.accent : "#10b981") : "#66000000"
                            border.width: 1
                            border.color: modelData.enabled ? "transparent" : "#29ffffff"

                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                y: 2
                                x: modelData.enabled ? 19 : 3
                                color: "#ffffff"
                                Behavior on x { NumberAnimation { duration: 110 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.controller && root.instancesModel) {
                                        root.controller.toggle_instance_mod(root.instancesModel.selected_id, modelData.filename, root.kind)
                                    }
                                }
                            }
                        }

                        // Mod Icon
                        Rectangle {
                            width: 32
                            height: 32
                            radius: 6
                            color: "#33000000"
                            border.width: 1
                            border.color: "#1fffffff"

                            Image {
                                visible: (modelData.icon || "").length > 0
                                anchors.fill: parent
                                anchors.margins: 2
                                source: modelData.icon || ""
                                fillMode: Image.PreserveAspectFit
                            }
                            Icon {
                                visible: !(modelData.icon || "").length
                                anchors.centerIn: parent
                                width: 15; height: 15; name: "package"; color: "#9ca3af"
                            }
                        }

                        // Filename + Pin + Update Badge
                        Row {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: cleanName
                                color: modelData.enabled ? "#f3f4f6" : "#9ca3af"
                                font.strikeout: !modelData.enabled
                                font.pixelSize: 12
                                font.bold: modelData.enabled
                            }

                            Rectangle {
                                visible: isPinned
                                height: 18
                                width: 52
                                radius: 5
                                color: "#26f59e0b"
                                border.width: 1
                                border.color: "#59f59e0b"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "FIJADO"
                                    color: "#fcd34d"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                visible: !!updateInfo
                                height: 20
                                width: updText.implicitWidth + 16
                                radius: 6
                                color: root.theme ? root.theme.accent : "#10b981"
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    id: updText
                                    anchors.centerIn: parent
                                    text: updateInfo ? ("Actualizar a " + updateInfo.latest_version_number) : ""
                                    color: "#ffffff"
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.controller && root.instancesModel && updateInfo) {
                                            root.controller.update_single_content(
                                                root.instancesModel.selected_id,
                                                root.kind,
                                                modelData.filename,
                                                updateInfo.latest_version_id
                                            )
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            text: ((modelData.size || 0) / (1024 * 1024)).toFixed(2) + " MB"
                            color: "#9ca3af"
                            font.family: "Monospace"
                            font.pixelSize: 11
                        }

                        // Pin button
                        MouseArea {
                            width: 26; height: 26
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.toggle_mod_pin(root.instancesModel.selected_id, modelData.filename, root.kind)
                                }
                            }
                            Icon {
                                anchors.centerIn: parent
                                width: 13; height: 13; name: "pin"
                                color: isPinned ? "#f59e0b" : "#6b7280"
                            }
                        }

                        // Delete button
                        MouseArea {
                            width: 26; height: 26
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.delete_instance_mod(root.instancesModel.selected_id, modelData.filename, root.kind)
                                }
                            }
                            Icon {
                                anchors.centerIn: parent
                                width: 13; height: 13; name: "trash"; color: "#f87171"
                            }
                        }
                    }

                    MouseArea {
                        id: modArea
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                        acceptedButtons: Qt.RightButton
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                var pt = mapToItem(root, mouse.x, mouse.y)
                                root.requestContentMenu(
                                    pt.x,
                                    pt.y,
                                    modelData.filename,
                                    !!modelData.enabled,
                                    isPinned,
                                    updateInfo ? updateInfo.latest_version_number : ""
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
