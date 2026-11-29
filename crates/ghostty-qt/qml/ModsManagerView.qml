pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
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

    property string kind: "mods" // "mods" | "resourcepacks" | "shaderpacks" | "worlds" | "screenshots" | "schematics"
    readonly property bool isPackKind: kind === "mods" || kind === "resourcepacks" || kind === "shaderpacks"
    property string searchQuery: ""
    property string filterState: "all" // "all" | "enabled" | "disabled"
    property bool showAuditPanel: false
    property bool moreMenuOpen: false
    property string previewShotUrl: ""
    property string previewShotName: ""
    property string transferItemName: ""
    property string transferItemKind: ""
    property bool transferMoveMode: false
    readonly property var transferTargets: {
        if (!instancesModel || !instancesModel.all_instances_json) return []
        var curId = instancesModel.selected_id || ""
        try {
            var arr = JSON.parse(instancesModel.all_instances_json)
            var out = []
            for (var i = 0; i < arr.length; i++) {
                var inst = arr[i]
                if (!inst || inst.id === curId) continue
                if (transferItemKind === "schematics" && controller && !controller.instance_supports_schematics(inst.id)) continue
                out.push(inst)
            }
            return out
        } catch (e) {
            return []
        }
    }
    function openTransferModal(itemName, itemKind) {
        root.transferItemName = itemName
        root.transferItemKind = itemKind
        root.transferMoveMode = false
        transferModal.isOpen = true
    }
    property var packCache: ({})
    property string activePackKey: ""
    property string requestedPackKey: ""
    TextEdit { id: modlistCopyHelper; visible: false }

    readonly property var worldsList: {
        try { return JSON.parse(controller ? controller.worlds_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var screenshotsList: {
        try { return JSON.parse(controller ? controller.screenshots_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var schematicsList: {
        try { return JSON.parse(controller ? controller.schematics_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var filteredWorlds: {
        var q = searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < worldsList.length; i++) {
            var w = worldsList[i]
            if (q.length > 0 && (w.folder_name || "").toLowerCase().indexOf(q) < 0) continue
            out.push(w)
        }
        return out
    }
    readonly property var filteredScreenshots: {
        var q = searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < screenshotsList.length; i++) {
            var s = screenshotsList[i]
            if (q.length > 0 && (s.filename || "").toLowerCase().indexOf(q) < 0) continue
            out.push(s)
        }
        return out
    }
    readonly property var filteredSchematics: {
        var q = searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < schematicsList.length; i++) {
            var sc = schematicsList[i]
            if (q.length > 0 && (sc.filename || "").toLowerCase().indexOf(q) < 0) continue
            out.push(sc)
        }
        return out
    }

    readonly property var modsList: {
        var curKey = (instancesModel ? instancesModel.selected_id : "") + ":" + kind
        if (packCache[curKey] !== undefined) {
            return packCache[curKey]
        }
        if (activePackKey === curKey) {
            try {
                return JSON.parse(controller ? controller.mods_json : "[]")
            } catch (e) {
                return []
            }
        }
        return []
    }

    Connections {
        target: root.controller
        function onMods_jsonChanged() {
            if (!root.controller) return
            var key = root.requestedPackKey
            if (!key || key.length === 0) {
                key = (root.instancesModel ? root.instancesModel.selected_id : "") + ":" + root.kind
            }
            try {
                var parsed = JSON.parse(root.controller.mods_json)
                var next = Object.assign({}, root.packCache)
                next[key] = parsed
                root.packCache = next
                root.activePackKey = key
            } catch (e) {}
            if (root.instancesModel && root.instancesModel.selected_id.length > 0) {
                root.controller.refresh_schematics_support(root.instancesModel.selected_id)
            }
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

    readonly property var missingDepIds: {
        var ids = []
        if (auditReport && auditReport.issues) {
            for (var i = 0; i < auditReport.issues.length; i++) {
                var iss = auditReport.issues[i]
                if (iss && iss.kind === "missing_dependency" && iss.mod_id && ids.indexOf(iss.mod_id) < 0) {
                    ids.push(iss.mod_id)
                }
            }
        }
        return ids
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

    readonly property int updatesCount: (updatesReport && updatesReport.updates) ? updatesReport.updates.length : 0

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
        if (!root.controller || !root.instancesModel || root.instancesModel.selected_id.length === 0) return
        var id = root.instancesModel.selected_id
        if (root.kind === "worlds") {
            root.controller.load_instance_worlds(id)
        } else if (root.kind === "screenshots") {
            root.controller.load_instance_screenshots(id)
        } else if (root.kind === "schematics") {
            root.controller.load_instance_schematics(id)
        } else {
            root.requestedPackKey = id + ":" + root.kind
            root.controller.load_instance_mods(id, root.kind)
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

    FilePickerModal {
        id: localModPicker
        theme: root.theme
        controller: root.controller
        extensionsCsv: "jar,zip"
        title: root.theme ? root.theme.tr("mods_import_title") : ""
        subtitle: root.theme ? root.theme.tr("mods_import_sub") : ""
        acceptLabel: root.theme ? root.theme.tr("mods_import_accept") : ""
        onFileSelected: function(filePath) {
            if (root.controller && root.instancesModel) {
                root.controller.import_local_mods(root.instancesModel.selected_id, filePath, root.kind)
            }
        }
    }

    FilePickerModal {
        id: schematicPicker
        theme: root.theme
        controller: root.controller
        extensionsCsv: "litematic,schem,schematic,nbt,bp"
        title: root.theme ? root.theme.tr("schematics_import_title") : "Importar Schematic"
        subtitle: root.theme ? root.theme.tr("schematics_import_sub") : ""
        acceptLabel: root.theme ? root.theme.tr("schematics_import_accept") : "Importar"
        onFileSelected: function(filePath) {
            if (root.controller && root.instancesModel) {
                root.controller.import_schematic(root.instancesModel.selected_id, filePath)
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
                        visible: root.isPackKind
                        spacing: 16
                        ColumnLayout {
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_active_caps") : "ACTIVOS"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: "" + root.enabledCount; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 26; color: "#1affffff" }
                        ColumnLayout {
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_inactive_caps") : "INACTIVOS"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: "" + (root.modsList.length - root.enabledCount); color: "#d1d5db"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Rectangle { visible: root.updatesCount > 0; Layout.preferredWidth: 1; Layout.preferredHeight: 26; color: "#1affffff" }
                        ColumnLayout {
                            visible: root.updatesCount > 0
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_updates_count_caps") : "UPDATES"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: "" + root.updatesCount; color: root.theme ? root.theme.accentHover : "#6ee7b7"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 26; color: "#1affffff" }
                        ColumnLayout {
                            spacing: 1
                            Text { Layout.alignment: Qt.AlignRight; text: root.theme ? root.theme.tr("mods_size_caps") : "PESO TOTAL"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.bold: true }
                            Text { Layout.alignment: Qt.AlignRight; text: root.totalMb.toFixed(1) + " MB"; color: "#f3f4f6"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.bold: true }
                        }
                    }

                    ColumnLayout {
                        visible: !root.isPackKind
                        spacing: 1
                        Text {
                            Layout.alignment: Qt.AlignRight
                            text: root.kind === "worlds"
                                ? (root.theme ? root.theme.tr("worlds_count_caps") : "MUNDOS")
                                : (root.kind === "screenshots"
                                    ? (root.theme ? root.theme.tr("shots_count_caps") : "CAPTURAS")
                                    : "SCHEMATICS")
                            color: "#9ca3af"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 9
                            font.bold: true
                        }
                        Text {
                            Layout.alignment: Qt.AlignRight
                            text: "" + (root.kind === "worlds" ? root.worldsList.length : (root.kind === "screenshots" ? root.screenshotsList.length : root.schematicsList.length))
                            color: root.theme ? root.theme.accent : "#10b981"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 14
                            font.bold: true
                        }
                    }
                }

                // Row 2: Search Input + Status Filter (sub-tabs live in SideNavRail accordion)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Search
                    GlassInput {
                        Layout.fillWidth: true
                        theme: root.theme
                        boxHeight: 32
                        cornerRadius: 8
                        leftIcon: "search"
                        placeholderText: root.theme ? root.theme.tr("mods_filter_placeholder") : "Filtrar archivos..."
                        text: root.searchQuery
                        onEdited: function(v) { root.searchQuery = v }
                    }

                    // Filter All/Enabled/Disabled
                    SegmentedControl {
                        visible: root.kind === "mods"
                        theme: root.theme
                        controlHeight: 32
                        cornerRadius: 8
                        equalWidths: false
                        currentValue: root.filterState
                        options: [
                            { id: "all",      label: root.theme ? root.theme.tr("all") : "Todos" },
                            { id: "enabled",  label: root.theme ? root.theme.tr("mods_filter_enabled") : "Activos" },
                            { id: "disabled", label: root.theme ? root.theme.tr("mods_filter_disabled") : "Inactivos" }
                        ]
                        onSelected: function(v) { root.filterState = v }
                    }
                }

                // Row 3: Action Toolbar consistente (solo 1 CTA primario + utilidades ghost + batch update + menú overflow ancho dinámico)
                RowLayout {
                    visible: root.isPackKind || root.kind === "screenshots" || root.kind === "worlds" || root.kind === "schematics"
                    Layout.fillWidth: true
                    spacing: 8

                    GhostButton {
                        visible: root.kind === "schematics"
                        theme: root.theme
                        variant: "primary"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: "upload"
                        text: root.theme ? root.theme.tr("schematics_import_btn") : "Importar"
                        onClicked: schematicPicker.isOpen = true
                    }

                    GhostButton {
                        visible: root.kind === "schematics"
                        theme: root.theme
                        variant: "ghost"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: "folder"
                        text: root.theme ? root.theme.tr("shots_open_folder_btn") : "Abrir carpeta"
                        onClicked: {
                            if (root.controller && root.instancesModel) {
                                root.controller.open_schematics_folder(root.instancesModel.selected_id)
                            }
                        }
                    }

                    GhostButton {
                        visible: root.kind === "screenshots"
                        theme: root.theme
                        variant: "ghost"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: "folder"
                        text: root.theme ? root.theme.tr("shots_open_folder_btn") : "Abrir carpeta"
                        onClicked: {
                            if (root.controller && root.instancesModel) {
                                root.controller.open_screenshots_folder(root.instancesModel.selected_id)
                            }
                        }
                    }

                    GhostButton {
                        visible: root.kind === "screenshots" || root.kind === "worlds" || root.kind === "schematics"
                        theme: root.theme
                        variant: "ghost"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: "refresh"
                        text: root.theme ? root.theme.tr("refresh_btn") : "Actualizar"
                        onClicked: root.reloadContent()
                    }

                    GhostButton {
                        visible: root.isPackKind
                        theme: root.theme
                        variant: "ghost"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: (root.controller && root.controller.is_checking_updates) ? "loader" : "refresh"
                        spinning: !!(root.controller && root.controller.is_checking_updates)
                        text: (root.controller && root.controller.is_checking_updates)
                            ? (root.theme ? root.theme.tr("mods_checking") : "Revisando...")
                            : (root.theme ? root.theme.tr("mods_check_updates") : "Buscar Actualizaciones")
                        onClicked: {
                            if (root.controller && root.instancesModel) {
                                root.controller.check_content_updates(root.instancesModel.selected_id, root.kind)
                            }
                        }
                    }

                    GhostButton {
                        visible: root.kind === "mods"
                        theme: root.theme
                        variant: "ghost"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: (root.controller && root.controller.is_auditing_mods) ? "loader" : "layers"
                        spinning: !!(root.controller && root.controller.is_auditing_mods)
                        text: (root.controller && root.controller.is_auditing_mods)
                            ? (root.theme ? root.theme.tr("mods_auditing") : "Verificando...")
                            : (root.theme ? root.theme.tr("mods_audit_btn") : "Verificar dependencias")
                        onClicked: {
                            root.showAuditPanel = true
                            if (root.controller && root.instancesModel) {
                                root.controller.audit_instance_mods(root.instancesModel.selected_id)
                            }
                        }
                    }

                    GhostButton {
                        visible: root.updatesCount > 0
                        theme: root.theme
                        variant: "accent_subtle"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 11
                        iconName: (root.controller && root.controller.is_checking_updates) ? "loader" : "download"
                        spinning: !!(root.controller && root.controller.is_checking_updates)
                        enabledButton: !(root.controller && root.controller.is_checking_updates)
                        text: root.theme ? root.theme.trFmt("mods_update_all_fmt", root.updatesCount) : ""
                        onClicked: {
                            if (root.controller && root.instancesModel && root.updatesReport && root.updatesReport.updates) {
                                root.controller.update_all_content(
                                    root.instancesModel.selected_id,
                                    root.kind,
                                    JSON.stringify(root.updatesReport.updates)
                                )
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Item {
                        visible: root.isPackKind
                        Layout.preferredWidth: modsMoreBtn.implicitWidth
                        Layout.preferredHeight: 32
                        GhostButton {
                            id: modsMoreBtn
                            theme: root.theme
                            compact: true
                            buttonHeight: 32
                            cornerRadius: 8
                            iconName: "more"
                            tooltipText: root.theme ? root.theme.tr("mods_more_actions") : ""
                            onClicked: root.moreMenuOpen = !root.moreMenuOpen
                        }
                        Popup {
                            visible: root.moreMenuOpen
                            onClosed: root.moreMenuOpen = false
                            width: Math.max(225, Math.ceil(modsMoreMenuCol.implicitWidth) + 22)
                            x: modsMoreBtn.width - width
                            y: 38
                            padding: 6
                            enter: Transition {
                                ParallelAnimation {
                                    NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                                    NumberAnimation { property: "scale"; from: 0.95; to: 1.0; duration: root.theme ? root.theme.durFast : 140; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] }
                                }
                            }
                            background: Rectangle { radius: 11; color: root.theme ? root.theme.bgElevated : "#1d222c"; border.width: 1; border.color: root.theme ? root.theme.borderStrong : "#1fffffff" }
                            contentItem: ColumnLayout {
                                id: modsMoreMenuCol
                                spacing: 2
                                GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 32; iconName: "upload"; text: root.theme ? root.theme.tr("mods_import_jar") : ""; onClicked: { root.moreMenuOpen = false; localModPicker.isOpen = true } }
                                GhostButton { visible: root.kind === "mods"; theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 32; iconName: "copy"; text: root.theme ? root.theme.tr("copy_modlist_btn") : ""; onClicked: { root.moreMenuOpen = false; if (root.controller && root.instancesModel) { modlistCopyHelper.text = root.controller.export_modlist_markdown(root.instancesModel.selected_id); modlistCopyHelper.selectAll(); modlistCopyHelper.copy() } } }
                            }
                        }
                    }

                    GhostButton {
                        visible: root.isPackKind
                        theme: root.theme
                        variant: "primary"
                        buttonHeight: 32
                        cornerRadius: 8
                        pixelSize: 11
                        horizontalPadding: 13
                        iconName: "plus"
                        text: root.theme ? root.theme.tr("mods_add_resources") : "Añadir recursos"
                        onClicked: root.openDiscoverTab()
                    }
                }
            }

            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1affffff" }
        }

        // Audit / Dependencies Report Banner
        Rectangle {
            visible: root.showAuditPanel && root.auditReport !== null
            Layout.fillWidth: true
            Layout.preferredHeight: auditCol.implicitHeight + 22
            color: (root.auditReport && root.auditReport.issues && root.auditReport.issues.length === 0) ? "#1610b981" : "#18f59e0b"

            ColumnLayout {
                id: auditCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        elide: Text.ElideRight
                        text: root.auditReport && root.auditReport.issues && root.auditReport.issues.length === 0
                            ? (root.theme ? root.theme.tr("mods_audit_ok") : "Dependencias verificadas.")
                            : (root.theme ? root.theme.trFmt("mods_audit_warn", "" + (root.auditReport && root.auditReport.issues ? root.auditReport.issues.length : 0)) : "")
                        color: (root.auditReport && root.auditReport.issues && root.auditReport.issues.length === 0) ? "#a7f3d0" : "#fef3c7"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.bold: true
                    }
                    GhostButton {
                        visible: root.missingDepIds.length > 0
                        theme: root.theme
                        variant: "accent_subtle"
                        buttonHeight: 26
                        cornerRadius: 7
                        pixelSize: 10
                        horizontalPadding: 10
                        iconName: (root.controller && root.controller.is_auditing_mods) ? "loader" : "download"
                        spinning: !!(root.controller && root.controller.is_auditing_mods)
                        enabledButton: !(root.controller && root.controller.is_auditing_mods)
                        text: root.theme ? root.theme.trFmt("mods_install_missing_fmt", root.missingDepIds.length) : ""
                        onClicked: {
                            if (root.controller && root.instancesModel) {
                                root.controller.install_missing_dependencies(
                                    root.instancesModel.selected_id,
                                    JSON.stringify(root.missingDepIds)
                                )
                            }
                        }
                    }
                    MouseArea {
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showAuditPanel = false
                        Icon { anchors.centerIn: parent; width: 12; height: 12; name: "x"; color: "#fde68a" }
                    }
                }

                Repeater {
                    model: root.auditReport && root.auditReport.issues ? root.auditReport.issues.slice(0, 5) : []
                    delegate: RowLayout {
                        id: issRow
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: "• " + issRow.modelData.filename + ": " + issRow.modelData.detail
                            color: "#fde68a"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }

                        GhostButton {
                            visible: issRow.modelData.kind === "missing_dependency" && !!issRow.modelData.mod_id
                            theme: root.theme
                            variant: "accent_subtle"
                            buttonHeight: 24
                            cornerRadius: 6
                            pixelSize: 10
                            horizontalPadding: 8
                            iconName: (root.controller && root.controller.is_auditing_mods) ? "loader" : "download"
                            spinning: !!(root.controller && root.controller.is_auditing_mods)
                            enabledButton: !(root.controller && root.controller.is_auditing_mods)
                            text: issRow.modelData.mod_id ? (root.theme ? root.theme.trFmt("mods_download_dep_fmt", issRow.modelData.mod_id) : "") : (root.theme ? root.theme.tr("mods_download_short") : "")
                            onClicked: {
                                if (root.controller && root.instancesModel && issRow.modelData.mod_id) {
                                    root.controller.install_mod_dependency(
                                        root.instancesModel.selected_id,
                                        issRow.modelData.mod_id
                                    )
                                }
                            }
                        }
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
                visible: root.isPackKind && root.filteredMods.length === 0 && !(root.controller && (root.controller.is_auditing_mods || root.controller.is_checking_updates))
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "idle"
                caption: root.theme ? root.theme.tr("mods_empty") : "No hay archivos en esta categoría todavía"
            }

            // Empty states for Worlds / Screenshots
            GhosttyMascot {
                visible: root.kind === "worlds" && root.filteredWorlds.length === 0
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "idle"
                caption: root.theme ? root.theme.tr("worlds_empty") : "No hay mundos en saves/ para esta instancia."
            }

            GhosttyMascot {
                visible: root.kind === "screenshots" && root.filteredScreenshots.length === 0
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "idle"
                caption: root.theme ? root.theme.tr("shots_empty") : "No hay capturas en screenshots/ todavía."
            }

            GhosttyMascot {
                visible: root.kind === "schematics" && root.filteredSchematics.length === 0
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "idle"
                caption: root.theme ? root.theme.tr("schematics_empty") : "No hay schematics (.litematic, .schem, .nbt) todavía."
            }

            // Schematics ListView
            ListView {
                id: schematicsListView
                visible: root.kind === "schematics" && root.filteredSchematics.length > 0
                anchors.fill: parent
                anchors.margins: 16
                spacing: 6
                clip: true
                model: root.filteredSchematics
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: schemCard
                    required property var modelData
                    width: schematicsListView.width
                    height: 54
                    radius: 12
                    color: schemHover.containsMouse ? "#12ffffff" : "#07ffffff"
                    border.width: 1
                    border.color: schemHover.containsMouse ? "#24ffffff" : "transparent"

                    MouseArea {
                        id: schemHover
                        anchors.fill: parent
                        hoverEnabled: true
                        z: -1
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: 6
                            color: "#33000000"
                            border.width: 1
                            border.color: "#1fffffff"
                            Icon {
                                anchors.centerIn: parent
                                width: 15; height: 15; name: "layers"
                                color: root.theme ? root.theme.accent : "#10b981"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: schemCard.modelData.filename || ""
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (schemCard.modelData.source_dir || "schematics") + " · " + ((schemCard.modelData.size_bytes || 0) / 1024).toFixed(1) + " KB"
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            Layout.preferredHeight: 20
                            Layout.preferredWidth: fmtTxt.implicitWidth + 14
                            radius: 6
                            color: root.theme ? root.theme.accentSoft : "#2210b981"
                            border.width: 1
                            border.color: root.theme ? root.theme.accentBorder : "#4410b981"
                            Text {
                                id: fmtTxt
                                anchors.centerIn: parent
                                text: schemCard.modelData.format || "SCHEM"
                                color: root.theme ? root.theme.accent : "#10b981"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 9
                                font.weight: Font.Medium
                            }
                        }

                        GhostButton {
                            theme: root.theme
                            compact: true
                            variant: "subtle"
                            buttonHeight: 26
                            cornerRadius: 7
                            iconName: "share"
                            tooltipText: root.theme ? root.theme.tr("xfer_btn_tip") : "Copiar o mover a otra instancia"
                            onClicked: root.openTransferModal(schemCard.modelData.filename, "schematics")
                        }

                        GhostButton {
                            theme: root.theme
                            compact: true
                            variant: "danger"
                            buttonHeight: 26
                            cornerRadius: 7
                            iconName: "trash"
                            tooltipText: root.theme ? root.theme.tr("delete_label") : ""
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.delete_schematic(root.instancesModel.selected_id, schemCard.modelData.source_dir, schemCard.modelData.filename)
                                }
                            }
                        }
                    }
                }
            }

            // Worlds ListView
            ListView {
                id: worldsListView
                visible: root.kind === "worlds" && root.filteredWorlds.length > 0
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8
                clip: true
                model: root.filteredWorlds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: worldCard
                    required property var modelData
                    width: worldsListView.width
                    height: 68
                    radius: 12
                    color: worldHover.containsMouse ? "#12ffffff" : "#07ffffff"
                    border.width: 1
                    border.color: worldHover.containsMouse ? "#24ffffff" : "transparent"

                    MouseArea {
                        id: worldHover
                        anchors.fill: parent
                        hoverEnabled: true
                        z: -1
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 44
                            radius: 8
                            color: "#33000000"
                            border.width: 1
                            border.color: "#1fffffff"
                            clip: true

                            Image {
                                visible: (worldCard.modelData.icon_url || "").length > 0
                                anchors.fill: parent
                                source: worldCard.modelData.icon_url || ""
                                fillMode: Image.PreserveAspectCrop
                            }
                            Icon {
                                visible: !(worldCard.modelData.icon_url || "").length
                                anchors.centerIn: parent
                                width: 18; height: 18; name: "folder"; color: "#9ca3af"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: worldCard.modelData.folder_name || ""
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: ((worldCard.modelData.size_bytes || 0) / (1024 * 1024)).toFixed(1) + " MB" + (worldCard.modelData.has_level_dat ? "" : (" · " + (root.theme ? root.theme.tr("worlds_no_level_dat") : "Sin level.dat")))
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 10
                            }
                        }

                        GhostButton {
                            theme: root.theme
                            compact: true
                            variant: "ghost"
                            buttonHeight: 30
                            cornerRadius: 8
                            iconName: "share"
                            tooltipText: root.theme ? root.theme.tr("xfer_btn_tip") : "Copiar o mover a otra instancia"
                            onClicked: root.openTransferModal(worldCard.modelData.folder_name, "worlds")
                        }

                        GhostButton {
                            theme: root.theme
                            variant: "ghost"
                            buttonHeight: 30
                            cornerRadius: 8
                            pixelSize: 11
                            iconName: (root.controller && root.controller.is_exporting_world) ? "loader" : "download"
                            spinning: !!(root.controller && root.controller.is_exporting_world)
                            enabledButton: !(root.controller && root.controller.is_exporting_world)
                            text: (root.controller && root.controller.is_exporting_world)
                                ? (root.theme ? root.theme.tr("worlds_exporting") : "Exportando...")
                                : (root.theme ? root.theme.tr("worlds_export_zip") : "Exportar .zip")
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.export_world_zip(root.instancesModel.selected_id, worldCard.modelData.folder_name)
                                }
                            }
                        }

                        GhostButton {
                            theme: root.theme
                            variant: "accent_subtle"
                            buttonHeight: 30
                            cornerRadius: 8
                            pixelSize: 11
                            iconName: "play"
                            text: root.theme ? root.theme.tr("worlds_quick_join") : "Entrar al mundo"
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.launch_world(root.instancesModel.selected_id, worldCard.modelData.folder_name)
                                }
                            }
                        }
                    }
                }
            }

            // Screenshots GridView
            GridView {
                id: screenshotsGrid
                visible: root.kind === "screenshots" && root.filteredScreenshots.length > 0
                anchors.fill: parent
                anchors.margins: 16
                cellWidth: Math.max(210, Math.floor(width / Math.max(1, Math.floor(width / 228))))
                cellHeight: 168
                clip: true
                model: root.filteredScreenshots
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    id: shotSlot
                    required property var modelData
                    width: screenshotsGrid.cellWidth
                    height: screenshotsGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 5
                        radius: 12
                        color: shotHover.containsMouse ? "#14ffffff" : "#08ffffff"
                        border.width: 1
                        border.color: shotHover.containsMouse ? "#28ffffff" : "#14ffffff"
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 8
                                color: "#22000000"
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: shotSlot.modelData.file_url || ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize.width: 400
                                    sourceSize.height: 240
                                }

                                MouseArea {
                                    id: shotHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.previewShotUrl = shotSlot.modelData.file_url || ""
                                        root.previewShotName = shotSlot.modelData.filename || ""
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    Layout.fillWidth: true
                                    text: shotSlot.modelData.filename || ""
                                    color: "#d1d5db"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                }
                                GhostButton {
                                    theme: root.theme
                                    compact: true
                                    variant: "subtle"
                                    buttonHeight: 24
                                    cornerRadius: 6
                                    iconName: "copy"
                                    tooltipText: root.theme ? root.theme.tr("shots_copy_btn") : "Copiar imagen"
                                    onClicked: {
                                        if (root.controller && root.instancesModel) {
                                            root.controller.copy_screenshot_to_clipboard(root.instancesModel.selected_id, shotSlot.modelData.filename)
                                        }
                                    }
                                }
                                GhostButton {
                                    theme: root.theme
                                    compact: true
                                    variant: "danger"
                                    buttonHeight: 24
                                    cornerRadius: 6
                                    iconName: "trash"
                                    tooltipText: root.theme ? root.theme.tr("shots_delete_btn") : "Eliminar"
                                    onClicked: {
                                        if (root.controller && root.instancesModel) {
                                            root.controller.delete_screenshot(root.instancesModel.selected_id, shotSlot.modelData.filename)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ListView {
                id: modsListView
                visible: root.isPackKind && root.filteredMods.length > 0
                anchors.fill: parent
                anchors.margins: 16
                spacing: 6
                clip: true
                model: root.filteredMods
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: modCard
                    required property var modelData
                    width: modsListView.width
                    height: 52
                    radius: 12
                    color: modArea.containsMouse ? "#12ffffff" : "#07ffffff"
                    border.width: 1
                    border.color: modArea.containsMouse ? "#24ffffff" : "transparent"

                    readonly property string cleanName: (modCard.modelData.filename || "").replace(/(\.disabled)+$/, "")
                    readonly property bool isPinned: root.pinnedList.indexOf(cleanName) >= 0
                    readonly property var updateInfo: root.updatesByFilename[modCard.modelData.filename]

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        // Toggle Switch
                        Rectangle {
                            visible: root.kind === "mods"
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 20
                            radius: 10
                            color: modCard.modelData.enabled ? (root.theme ? root.theme.accent : "#10b981") : "#66000000"
                            border.width: 1
                            border.color: modCard.modelData.enabled ? "transparent" : "#29ffffff"

                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                y: 2
                                x: modCard.modelData.enabled ? 19 : 3
                                color: "#ffffff"
                                Behavior on x { NumberAnimation { duration: 110 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.controller && root.instancesModel) {
                                        root.controller.toggle_instance_mod(root.instancesModel.selected_id, modCard.modelData.filename, root.kind)
                                    }
                                }
                            }
                        }

                        // Mod Icon
                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: 6
                            color: "#33000000"
                            border.width: 1
                            border.color: "#1fffffff"

                            Image {
                                visible: (modCard.modelData.icon || "").length > 0
                                anchors.fill: parent
                                anchors.margins: 2
                                source: modCard.modelData.icon || ""
                                fillMode: Image.PreserveAspectFit
                            }
                            Icon {
                                visible: !(modCard.modelData.icon || "").length
                                anchors.centerIn: parent
                                width: 15; height: 15; name: "package"; color: "#9ca3af"
                            }
                        }

                        // Filename + Pin
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                elide: Text.ElideRight
                                text: modCard.cleanName
                                color: modCard.modelData.enabled ? "#f3f4f6" : "#9ca3af"
                                font.strikeout: !modCard.modelData.enabled
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                font.bold: modCard.modelData.enabled
                            }

                            Rectangle {
                                visible: modCard.isPinned
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: pinnedTxt.implicitWidth + 12
                                radius: 5
                                color: "#26f59e0b"
                                border.width: 1
                                border.color: "#59f59e0b"
                                Text {
                                    id: pinnedTxt
                                    anchors.centerIn: parent
                                    text: root.theme ? root.theme.tr("mods_pinned_caps") : ""
                                    color: "#fcd34d"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        // Compact subtle-accent update button placed immediately left of file size
                        GhostButton {
                            visible: !!modCard.updateInfo
                            theme: root.theme
                            variant: "accent_subtle"
                            buttonHeight: 26
                            cornerRadius: 7
                            pixelSize: 10
                            horizontalPadding: 9
                            iconName: "download"
                            text: root.theme ? root.theme.tr("mods_update_short") : ""
                            tooltipText: modCard.updateInfo ? (root.theme ? root.theme.trFmt("mods_update_to_fmt", modCard.updateInfo.latest_version_number) : "") : ""
                            onClicked: {
                                if (root.controller && root.instancesModel && modCard.updateInfo) {
                                    root.controller.update_single_content(
                                        root.instancesModel.selected_id,
                                        root.kind,
                                        modCard.modelData.filename,
                                        modCard.updateInfo.latest_version_id
                                    )
                                }
                            }
                        }

                        Text {
                            Layout.preferredWidth: 64
                            horizontalAlignment: Text.AlignRight
                            text: ((modCard.modelData.size || 0) / (1024 * 1024)).toFixed(2) + " MB"
                            color: "#9ca3af"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 11
                        }

                        // Transfer button (resourcepacks / shaderpacks)
                        GhostButton {
                            visible: root.kind === "resourcepacks" || root.kind === "shaderpacks"
                            theme: root.theme
                            compact: true
                            variant: "subtle"
                            buttonHeight: 26
                            cornerRadius: 7
                            pixelSize: 11
                            iconName: "share"
                            tooltipText: root.theme ? root.theme.tr("xfer_btn_tip") : "Copiar o mover a otra instancia"
                            onClicked: root.openTransferModal(modCard.modelData.filename, root.kind)
                        }

                        // Pin button
                        GhostButton {
                            theme: root.theme
                            compact: true
                            variant: modCard.isPinned ? "accent_subtle" : "subtle"
                            buttonHeight: 26
                            cornerRadius: 7
                            pixelSize: 11
                            iconName: "pin"
                            tooltipText: modCard.isPinned ? (root.theme ? root.theme.tr("mods_unpin_tip") : "") : (root.theme ? root.theme.tr("mods_pin_tip") : "")
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.toggle_mod_pin(root.instancesModel.selected_id, modCard.modelData.filename, root.kind)
                                }
                            }
                        }

                        // Delete button
                        GhostButton {
                            theme: root.theme
                            compact: true
                            variant: "subtle"
                            buttonHeight: 26
                            cornerRadius: 7
                            iconName: "share"
                            tooltipText: root.theme ? root.theme.tr("xfer_btn_tip") : "Copiar o mover a otra instancia"
                            onClicked: root.openTransferModal(schemCard.modelData.filename, "schematics")
                        }

                        GhostButton {
                            theme: root.theme
                            compact: true
                            variant: "danger"
                            buttonHeight: 26
                            cornerRadius: 7
                            pixelSize: 11
                            iconName: "trash"
                            tooltipText: root.theme ? root.theme.tr("delete_label") : ""
                            onClicked: {
                                if (root.controller && root.instancesModel) {
                                    root.controller.delete_instance_mod(root.instancesModel.selected_id, modCard.modelData.filename, root.kind)
                                }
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
                                    modCard.modelData.filename,
                                    !!modCard.modelData.enabled,
                                    modCard.isPinned,
                                    modCard.updateInfo ? modCard.updateInfo.latest_version_number : ""
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    // Lightbox Preview for Screenshots
    Rectangle {
        visible: root.previewShotUrl.length > 0
        anchors.fill: parent
        z: 50
        color: "#d9080a0f"

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.previewShotUrl = ""
                root.previewShotName = ""
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    Layout.fillWidth: true
                    text: root.previewShotName
                    color: "#f3f4f6"
                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                    font.pixelSize: 13
                    elide: Text.ElideMiddle
                }
                GhostButton {
                    theme: root.theme
                    variant: "accent_subtle"
                    buttonHeight: 32
                    cornerRadius: 8
                    iconName: "copy"
                    text: root.theme ? root.theme.tr("shots_copy_btn") : "Copiar imagen"
                    onClicked: {
                        if (root.controller && root.instancesModel) {
                            root.controller.copy_screenshot_to_clipboard(root.instancesModel.selected_id, root.previewShotName)
                        }
                    }
                }
                GhostButton {
                    theme: root.theme
                    compact: true
                    variant: "ghost"
                    buttonHeight: 32
                    cornerRadius: 8
                    iconName: "x"
                    onClicked: {
                        root.previewShotUrl = ""
                        root.previewShotName = ""
                    }
                }
            }

            Image {
                Layout.fillWidth: true
                Layout.fillHeight: true
                source: root.previewShotUrl
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
        }
    }

    // Smart Drag & Drop Area covering the whole Manage view
    DropArea {
        id: smartDropArea
        anchors.fill: parent
        z: 45
        onDropped: function(drop) {
            if (!root.controller || !root.instancesModel || root.instancesModel.selected_id.length === 0) return
            var urls = []
            if (drop.urls) {
                for (var i = 0; i < drop.urls.length; i++) {
                    urls.push(drop.urls[i].toString())
                }
            }
            if (urls.length > 0) {
                drop.acceptProposedAction()
                root.controller.import_dropped_files(root.instancesModel.selected_id, JSON.stringify(urls), root.kind)
            }
        }

        Rectangle {
            visible: smartDropArea.containsDrag
            anchors.fill: parent
            anchors.margins: 12
            radius: 16
            color: root.theme ? root.theme.rgba(root.theme.accent, 0.14) : "#2410b981"
            border.width: 2
            border.color: root.theme ? root.theme.accent : "#10b981"

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36; size: 36
                    name: "upload"
                    color: root.theme ? root.theme.accent : "#10b981"
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.theme ? root.theme.tr("drop_overlay_title") : "Suelta archivos para importar"
                    color: "#f4f6f9"
                    font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.theme ? root.theme.tr("drop_overlay_sub") : ""
                    color: "#d1d5db"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 11
                }
            }
        }
    }

    // Cross-instance Copy/Move Modal
    ModalShell {
        id: transferModal
        theme: root.theme
        modalWidth: 440
        modalHeight: 420
        title: root.theme ? root.theme.tr("xfer_modal_title") : "Transferir a otra instancia"
        subtitle: root.transferItemName
        headerIcon: "share"
        onCloseRequested: transferModal.isOpen = false

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: root.theme ? root.theme.tr("xfer_modal_sub") : "Selecciona la instancia destino:"
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 11
                }
                SegmentedControl {
                    theme: root.theme
                    controlHeight: 30
                    cornerRadius: 8
                    equalWidths: false
                    currentValue: root.transferMoveMode ? "move" : "copy"
                    options: [
                        { id: "copy", label: root.theme ? root.theme.tr("xfer_mode_copy") : "Copiar" },
                        { id: "move", label: root.theme ? root.theme.tr("xfer_mode_move") : "Mover" }
                    ]
                    onSelected: function(v) { root.transferMoveMode = (v === "move") }
                }
            }

            Text {
                visible: root.transferTargets.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 24
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: root.theme ? root.theme.tr("xfer_no_targets") : "No hay otras instancias compatibles disponibles."
                color: "#9ca3af"
                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                font.pixelSize: 12
            }

            ListView {
                visible: root.transferTargets.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                clip: true
                model: root.transferTargets
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: xferRow
                    required property var modelData
                    width: ListView.view.width
                    height: 48
                    radius: 10
                    color: xferHover.containsMouse ? "#14ffffff" : "#08ffffff"
                    border.width: 1
                    border.color: xferHover.containsMouse ? (root.theme ? root.theme.accentBorder : "#4410b981") : "#14ffffff"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        InstanceIcon {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28
                            iconSource: xferRow.modelData.icon || "minecraft"
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: xferRow.modelData.name || ""
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (xferRow.modelData.loader || "").toUpperCase() + " · " + (xferRow.modelData.mc_version || "")
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 10
                            }
                        }
                        Icon {
                            Layout.preferredWidth: 14; Layout.preferredHeight: 14; size: 14
                            name: "chevron-right"
                            color: xferHover.containsMouse ? (root.theme ? root.theme.accent : "#10b981") : "#6b7280"
                        }
                    }

                    MouseArea {
                        id: xferHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            transferModal.isOpen = false
                            if (root.controller && root.instancesModel) {
                                root.controller.transfer_content_between_instances(
                                    root.instancesModel.selected_id,
                                    xferRow.modelData.id,
                                    root.transferItemKind,
                                    root.transferItemName,
                                    root.transferMoveMode
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
