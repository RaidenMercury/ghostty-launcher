import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "atoms"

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

        // Top Header (transparent background so outer rounded corners have zero pointy artifacts)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 158
            height: 158

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                // Row 1: Instance Info + Right-Aligned Counters (ColumnLayout avoids width overflow!)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    InstanceIcon {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        width: 36; height: 36
                        iconSource: root.instancesModel ? root.instancesModel.selected_icon : "minecraft"
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: root.instancesModel ? root.instancesModel.selected_name : (root.theme ? root.theme.tr("mods_no_instance") : "Sin estancia seleccionada")
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                            font.pixelSize: 16
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.instancesModel
                                ? (root.instancesModel.selected_loader.toUpperCase() + " · Minecraft " + root.instancesModel.selected_version)
                                : ""
                            color: "#9ca3af"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        spacing: 16
                        ColumnLayout {
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_active_caps") : "ACTIVOS"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: "" + root.enabledCount; color: "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 26; color: "#1affffff" }
                        ColumnLayout {
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_inactive_caps") : "INACTIVOS"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: "" + (root.modsList.length - root.enabledCount); color: "#d1d5db"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 26; color: "#1affffff" }
                        ColumnLayout {
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_size_caps") : "PESO TOTAL"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: root.totalMb.toFixed(1) + " MB"; color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                    }
                }

                // Row 2: Kind Tabs + Search Input + Status Filter
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: kindRow.implicitWidth + 8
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
                                    { id: "mods", key: "mods_tab_mods" },
                                    { id: "resourcepacks", key: "mods_tab_res" },
                                    { id: "shaderpacks", key: "mods_tab_shaders" }
                                ]
                                delegate: Rectangle {
                                    id: modKindBtn
                                    height: 24
                                    width: kTxt.implicitWidth + 16
                                    radius: 6
                                    readonly property bool active: root.kind === modelData.id
                                    color: active ? (root.theme ? root.theme.accent : "#10b981") : (mkArea.containsMouse ? "#14ffffff" : "transparent")
                                    scale: mkArea.pressed ? 0.97 : 1.0
                                    Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                                    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                                    PointerGlow {
                                        theme: root.theme; enabledGlow: !modKindBtn.active; cornerRadius: 6; glowRadius: 52; maxOpacity: 0.22
                                        activeOverride: mkArea.containsMouse; manualX: mkArea.containsMouse ? mkArea.mouseX : -1; manualY: mkArea.containsMouse ? mkArea.mouseY : -1
                                    }
                                    Text {
                                        id: kTxt
                                        anchors.centerIn: parent
                                        text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                                        color: parent.active ? "#ffffff" : (mkArea.containsMouse ? "#f4f6f9" : "#d1d5db")
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 11
                                        font.bold: parent.active
                                    }
                                    MouseArea {
                                        id: mkArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.kind = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Search
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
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
                            Icon { Layout.preferredWidth: 13; Layout.preferredHeight: 13; width: 13; height: 13; name: "search"; color: "#9ca3af" }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: root.theme ? root.theme.tr("mods_filter_placeholder") : "Filtrar archivos..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                background: Item {}
                                onTextChanged: root.searchQuery = text
                            }
                        }
                    }

                    // Filter All/Enabled/Disabled
                    Rectangle {
                        visible: root.kind === "mods"
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: stFilterRow.implicitWidth + 8
                        height: 32; width: stFilterRow.implicitWidth + 8
                        radius: 8
                        color: "#0dffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: stFilterRow
                            anchors.centerIn: parent
                            spacing: 4
                            Repeater {
                                model: [
                                    { id: "all", key: "all" },
                                    { id: "enabled", key: "mods_filter_enabled" },
                                    { id: "disabled", key: "mods_filter_disabled" }
                                ]
                                delegate: Rectangle {
                                    height: 24
                                    width: fTxt.implicitWidth + 14
                                    radius: 6
                                    readonly property bool active: root.filterState === modelData.id
                                    color: active ? "#1fffffff" : "transparent"
                                    Text {
                                        id: fTxt
                                        anchors.centerIn: parent
                                        text: root.theme ? root.theme.tr(modelData.key) : modelData.id
                                        color: parent.active ? "#ffffff" : "#9ca3af"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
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
                    }
                }

                // Row 3: Action Buttons Toolbar (Auditar, Buscar Actualizaciones, Importar, Añadir recursos, Carpeta)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        visible: root.kind === "mods"
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: audRow.implicitWidth + 18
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
                                text: (root.controller && root.controller.is_auditing_mods)
                                    ? (root.theme ? root.theme.tr("mods_auditing") : "Auditando...")
                                    : (root.theme ? root.theme.tr("mods_audit_btn") : "Auditar Mods")
                                color: "#e5e7eb"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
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
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: chkRow.implicitWidth + 18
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
                                text: (root.controller && root.controller.is_checking_updates)
                                    ? (root.theme ? root.theme.tr("mods_checking") : "Revisando...")
                                    : (root.theme ? root.theme.tr("mods_check_updates") : "Buscar Actualizaciones")
                                color: "#e5e7eb"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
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
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: impRow.implicitWidth + 18
                        height: 32
                        width: impRow.implicitWidth + 18
                        radius: 8
                        color: impArea.containsMouse ? "#1affffff" : "#0bffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: impRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { width: 13; height: 13; name: "upload"; color: "#e5e7eb"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: root.theme ? root.theme.tr("import_btn") : "Importar"
                                color: "#e5e7eb"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: impArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: localModDialog.open()
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: addCatRow.implicitWidth + 20
                        height: 32
                        width: addCatRow.implicitWidth + 20
                        radius: 8
                        color: addCatArea.containsMouse ? (root.theme ? root.theme.accentHover : "#34d399") : (root.theme ? root.theme.accent : "#10b981")

                        SoftGlow {
                            anchors.fill: parent
                            z: -1
                            radius: 8
                            spread: 1
                            blurMax: 20
                            blurAmount: 0.85
                            glowColor: root.theme ? root.theme.accent : "#10b981"
                            glowOpacity: addCatArea.containsMouse ? 0.56 : 0.28
                        }

                        Row {
                            id: addCatRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { width: 13; height: 13; name: "plus"; color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: root.theme ? root.theme.tr("mods_add_resources") : "Añadir recursos"
                                color: "#ffffff"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: addCatArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openDiscoverTab()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: openFolderModsRow.implicitWidth + 18
                        height: 32
                        width: openFolderModsRow.implicitWidth + 18
                        radius: 8
                        color: openFolderModsArea.containsMouse ? "#1affffff" : "#0bffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: openFolderModsRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { width: 13; height: 13; name: "folder"; color: "#d1d5db"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: root.theme ? root.theme.tr("mods_folder_btn") : "Carpeta"
                                color: "#d1d5db"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: openFolderModsArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.controller && root.instancesModel) root.controller.open_instance_folder(root.instancesModel.selected_id)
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
                            ? (root.theme ? root.theme.tr("mods_audit_ok") : "Auditoría completada.")
                            : (root.theme ? root.theme.trFmt("mods_audit_warn", "" + (root.auditReport && root.auditReport.issues ? root.auditReport.issues.length : 0)) : "")
                        color: "#fef3c7"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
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
                visible: root.controller && (root.controller.is_auditing_mods || root.controller.is_checking_updates)
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "loading"
                caption: root.theme ? root.theme.tr("mods_scanning") : "Escaneando archivos locales..."
                z: 5
            }

            GhosttyMascot {
                visible: root.filteredMods.length === 0 && !(root.controller && (root.controller.is_auditing_mods || root.controller.is_checking_updates))
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "idle"
                caption: root.theme ? root.theme.tr("mods_empty") : "No hay archivos en esta categoría todavía"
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
                            font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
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
