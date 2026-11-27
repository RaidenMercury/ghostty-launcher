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

    property string kind: "mods" // "mods" | "resourcepacks" | "shaderpacks"
    property string searchQuery: ""
    property string filterState: "all" // "all" | "enabled" | "disabled"
    property bool showAuditPanel: false
    property bool moreMenuOpen: false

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
                }

                // Row 2: Kind Tabs + Search Input + Status Filter
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    SegmentedControl {
                        theme: root.theme
                        controlHeight: 32
                        cornerRadius: 8
                        equalWidths: false
                        currentValue: root.kind
                        options: [
                            { id: "mods",          label: root.theme ? root.theme.tr("mods_tab_mods") : "Mods" },
                            { id: "resourcepacks", label: root.theme ? root.theme.tr("mods_tab_res") : "Texturas" },
                            { id: "shaderpacks",   label: root.theme ? root.theme.tr("mods_tab_shaders") : "Shaders" }
                        ]
                        onSelected: function(v) { root.kind = v }
                    }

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
                    Layout.fillWidth: true
                    spacing: 8

                    GhostButton {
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
                        width: modsMoreBtn.implicitWidth; height: 32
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
                                GhostButton { theme: root.theme; fillWidth: true; alignLeft: true; variant: "subtle"; buttonHeight: 32; iconName: "folder"; text: root.theme ? root.theme.tr("open_folder") : ""; onClicked: { root.moreMenuOpen = false; if (root.controller && root.instancesModel) root.controller.open_instance_folder(root.instancesModel.selected_id) } }
                            }
                        }
                    }

                    GhostButton {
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
}
