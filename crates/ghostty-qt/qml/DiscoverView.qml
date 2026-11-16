import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel

    radius: 14
    color: root.theme ? root.theme.bgSurface : "#12151b"
    border.width: 1
    border.color: root.theme ? root.theme.borderStrong : "#1fffffff"
    clip: true

    property string provider: "modrinth" // "modrinth" | "curseforge" | "ftb"
    property string projectType: "mod"
    property string query: ""
    property string loaderFilter: instancesModel && instancesModel.selected_loader.length > 0 ? instancesModel.selected_loader : "all"
    property string versionFilter: instancesModel && instancesModel.selected_version.length > 0 ? instancesModel.selected_version : "all"
    property string sortBy: "downloads"
    property var selectedHitForVersions: null

    readonly property var hits: {
        try { return JSON.parse(controller ? controller.discover_hits_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var featuredHits: root.query.trim() === "" && root.hits.length >= 3 ? root.hits.slice(0, 3) : []
    readonly property var versionsList: {
        try { return JSON.parse(controller ? controller.discover_versions_json : "[]") }
        catch (e) { return [] }
    }

    function runSearch() {
        if (!root.controller) return
        root.controller.search_discover(root.provider, root.query, root.loaderFilter, root.versionFilter, root.projectType, root.sortBy)
    }

    function formatDl(n) {
        var v = Number(n || 0)
        if (v >= 1000000) return (v / 1000000).toFixed(1) + "M"
        if (v >= 1000) return (v / 1000).toFixed(1) + "k"
        return "" + v
    }

    Component.onCompleted: runSearch()
    onVisibleChanged: if (visible && hits.length === 0) runSearch()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        // Row 1: Provider tabs + Content Type tabs (exacto a 02_wk_discover.png)
        Flow {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                height: 36; width: provRow.implicitWidth + 8; radius: 10
                color: root.theme ? root.theme.bgCard : "#171b23"
                border.width: 1; border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
                Row {
                    id: provRow; anchors.centerIn: parent; spacing: 3
                    Repeater {
                        model: [
                            { id: "modrinth",   label: "Modrinth",   icon: "compass" },
                            { id: "curseforge", label: "CurseForge", icon: "star" },
                            { id: "ftb",        label: "FTB",        icon: "package" }
                        ]
                        delegate: Rectangle {
                            id: provBtn
                            required property var modelData
                            height: 28; width: pRow.implicitWidth + 18; radius: 7
                            readonly property bool active: root.provider === modelData.id
                            color: active ? (root.theme ? root.theme.accent : "#10b981") : (pArea.containsMouse ? "#12ffffff" : "transparent")
                            scale: pArea.pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                            PointerGlow {
                                theme: root.theme; enabledGlow: !provBtn.active; cornerRadius: 7; glowRadius: 56; maxOpacity: 0.22
                                activeOverride: pArea.containsMouse; manualX: pArea.containsMouse ? pArea.mouseX : -1; manualY: pArea.containsMouse ? pArea.mouseY : -1
                            }
                            Row {
                                id: pRow; anchors.centerIn: parent; spacing: 6
                                Icon { width: 13; height: 13; name: modelData.icon; color: provBtn.active ? (root.theme ? root.theme.accentFg : "#ffffff") : (pArea.containsMouse ? "#f4f6f9" : "#9ca3af"); anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: modelData.label
                                    color: provBtn.active ? (root.theme ? root.theme.accentFg : "#ffffff") : (pArea.containsMouse ? "#f4f6f9" : "#d1d5db")
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: provBtn.active ? Font.DemiBold : Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                id: pArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.provider = modelData.id; root.runSearch() }
                            }
                        }
                    }
                }
            }

            Rectangle {
                height: 36; width: kindRow.implicitWidth + 8; radius: 10
                color: root.theme ? root.theme.bgCard : "#171b23"
                border.width: 1; border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
                Row {
                    id: kindRow; anchors.centerIn: parent; spacing: 3
                    Repeater {
                        model: [
                            { id: "mod",          labelKey: "disc_mods",      icon: "package" },
                            { id: "modpack",      labelKey: "modpacks",       icon: "layers" },
                            { id: "resourcepack", labelKey: "disc_textures",  icon: "image" },
                            { id: "shader",       labelKey: "disc_shaders",   icon: "sparkles" }
                        ]
                        delegate: Rectangle {
                            id: kindBtn
                            required property var modelData
                            height: 28; width: kRow.implicitWidth + 18; radius: 7
                            readonly property bool active: root.projectType === modelData.id
                            color: active ? (root.theme ? root.theme.accent : "#10b981") : (kArea.containsMouse ? "#12ffffff" : "transparent")
                            scale: kArea.pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                            PointerGlow {
                                theme: root.theme; enabledGlow: !kindBtn.active; cornerRadius: 7; glowRadius: 56; maxOpacity: 0.22
                                activeOverride: kArea.containsMouse; manualX: kArea.containsMouse ? kArea.mouseX : -1; manualY: kArea.containsMouse ? kArea.mouseY : -1
                            }
                            Row {
                                id: kRow; anchors.centerIn: parent; spacing: 6
                                Icon { width: 13; height: 13; name: modelData.icon; color: kindBtn.active ? (root.theme ? root.theme.accentFg : "#ffffff") : (kArea.containsMouse ? "#f4f6f9" : "#9ca3af"); anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: root.theme ? root.theme.tr(modelData.labelKey) : modelData.id
                                    color: kindBtn.active ? (root.theme ? root.theme.accentFg : "#ffffff") : (kArea.containsMouse ? "#f4f6f9" : "#d1d5db")
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: kindBtn.active ? Font.DemiBold : Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                id: kArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.projectType = modelData.id; root.runSearch() }
                            }
                        }
                    }
                }
            }
        }

        // Row 2: Search input
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            GlassInput {
                Layout.preferredWidth: Math.min(380, root.width * 0.45)
                theme: root.theme
                boxHeight: 36
                leftIcon: "search"
                placeholderText: "Buscar en " + root.provider.toUpperCase() + "..."
                onEdited: function(v) { root.query = v }
                onAccepted: root.runSearch()
            }
            GhostButton {
                theme: root.theme; buttonHeight: 36; iconName: "search"; text: root.theme ? root.theme.tr("disc_search_btn") : "Buscar"
                onClicked: root.runSearch()
            }
            Item { Layout.fillWidth: true }
        }

        // Row 3: GlassSelect Filters + Count (exacto a 02_wk_discover.png)
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text { text: "LOADER:"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
            GlassSelect {
                theme: root.theme; compact: true; controlHeight: 32
                currentValue: root.loaderFilter
                options: [
                    { value: "all", label: "Todos", badge: "" },
                    { value: "fabric", label: "Fabric", badge: "" },
                    { value: "neoforge", label: "NeoForge", badge: "" },
                    { value: "forge", label: "Forge", badge: "" },
                    { value: "quilt", label: "Quilt", badge: "" }
                ]
                onValueSelected: function(v) { root.loaderFilter = v; root.runSearch() }
            }

            Text { text: "VERSIÓN MC:"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
            GlassSelect {
                theme: root.theme; compact: true; controlHeight: 32
                currentValue: root.versionFilter
                options: {
                    var arr = [{ value: "all", label: "Todas", badge: "" }]
                    if (root.instancesModel && root.instancesModel.selected_version.length > 0) {
                        arr.push({ value: root.instancesModel.selected_version, label: root.instancesModel.selected_version, badge: "ACTIVA" })
                    }
                    arr.push({ value: "1.21.4", label: "1.21.4", badge: "" }, { value: "1.21.1", label: "1.21.1", badge: "" }, { value: "1.20.1", label: "1.20.1", badge: "" })
                    return arr
                }
                onValueSelected: function(v) { root.versionFilter = v; root.runSearch() }
            }

            Text { text: "ORDEN:"; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
            GlassSelect {
                theme: root.theme; compact: true; controlHeight: 32
                currentValue: root.sortBy
                options: [
                    { value: "downloads", label: "Populares", badge: "" },
                    { value: "relevance", label: "Relevancia", badge: "" },
                    { value: "newest",    label: "Recientes", badge: "" }
                ]
                onValueSelected: function(v) { root.sortBy = v; root.runSearch() }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.hits.length + " recursos (" + root.provider.toUpperCase() + ")"
                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11
            }
        }

        // Scrollable Catalog
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: catalogCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: catalogCol
                width: parent.width
                spacing: 14

                // DESTACADOS EN MODRINTH (3 cards horizontales)
                ColumnLayout {
                    visible: root.featuredHits.length > 0
                    Layout.fillWidth: true
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 7
                        Icon { Layout.preferredWidth: 14; Layout.preferredHeight: 14; name: "sparkles"; color: root.theme ? root.theme.accent : "#10b981" }
                        Text {
                            Layout.fillWidth: true
                            text: "DESTACADOS EN " + root.provider.toUpperCase()
                            color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold
                        }
                        Text {
                            visible: root.instancesModel && root.instancesModel.selected_name.length > 0
                            text: "Destino: " + (root.instancesModel ? root.instancesModel.selected_name : "")
                            color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Repeater {
                            model: root.featuredHits
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 148
                                radius: 12
                                color: root.theme ? root.theme.bgCard : "#171b23"
                                border.width: 1
                                border.color: featCardArea.containsMouse ? (root.theme ? root.theme.accentBorder : "#5510b981") : (root.theme ? root.theme.borderHairline : "#0fffffff")

                                MouseArea { id: featCardArea; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 13; spacing: 8
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 10
                                        Rectangle {
                                            Layout.preferredWidth: 40; Layout.preferredHeight: 40; radius: 9; color: "#0c0e12"; border.width: 1; border.color: "#14ffffff"; clip: true
                                            Image {
                                                anchors.fill: parent; anchors.margins: 2; source: modelData.icon_url || ""; fillMode: Image.PreserveAspectFit; smooth: true
                                                visible: status === Image.Ready
                                            }
                                            Icon { anchors.centerIn: parent; width: 18; height: 18; name: "package"; color: "#6b7280"; visible: !(modelData.icon_url || "").length }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                                            Text { Layout.fillWidth: true; text: modelData.title || ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight }
                                            Text { Layout.fillWidth: true; text: "por " + (modelData.author || ""); color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        text: modelData.description || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11
                                        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: root.formatDl(modelData.downloads) + " desc."
                                            color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 10
                                        }
                                        GhostButton {
                                            theme: root.theme; compact: true; buttonHeight: 28; cornerRadius: 8; iconName: "sliders"; pixelSize: 11
                                            onClicked: {
                                                root.selectedHitForVersions = modelData
                                                if (root.controller) root.controller.load_project_versions(modelData.project_id, root.loaderFilter, root.versionFilter)
                                            }
                                        }
                                        GhostButton {
                                            theme: root.theme; variant: "primary"; buttonHeight: 28; cornerRadius: 8; pixelSize: 11; horizontalPadding: 11; iconName: "download"
                                            text: modelData.project_type === "modpack" ? (root.theme ? root.theme.tr("new_instance") : "Crear") : (root.theme ? root.theme.tr("disc_install") : "Instalar")
                                            onClicked: if (root.controller) root.controller.install_discover_item(root.instancesModel ? root.instancesModel.selected_id : "", modelData.project_id, modelData.title, modelData.project_type || root.projectType, modelData.icon_url || "", root.instancesModel && root.instancesModel.selected_loader.length > 0 ? root.instancesModel.selected_loader : root.loaderFilter, root.instancesModel && root.instancesModel.selected_version.length > 0 ? root.instancesModel.selected_version : root.versionFilter, "")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // CATÁLOGO COMPLETO
                Text {
                    text: "CATÁLOGO COMPLETO"
                    color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold
                }

                Repeater {
                    model: root.hits
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        radius: 11
                        color: root.theme ? root.theme.bgCard : "#171b23"
                        border.width: 1
                        border.color: hitRowArea.containsMouse ? (root.theme ? root.theme.borderStrong : "#1fffffff") : (root.theme ? root.theme.borderHairline : "#0fffffff")

                        MouseArea { id: hitRowArea; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 13; anchors.rightMargin: 13; spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: 9; color: "#0c0e12"; border.width: 1; border.color: "#14ffffff"; clip: true
                                Image { anchors.fill: parent; anchors.margins: 2; source: modelData.icon_url || ""; fillMode: Image.PreserveAspectFit; smooth: true; visible: status === Image.Ready }
                                Icon { anchors.centerIn: parent; width: 18; height: 18; name: "package"; color: "#6b7280"; visible: !(modelData.icon_url || "").length }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                                RowLayout {
                                    spacing: 8
                                    Text { text: modelData.title || ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                                    Text { text: "por " + (modelData.author || ""); color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                                }
                                Text { Layout.fillWidth: true; text: modelData.description || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                            Text {
                                text: root.formatDl(modelData.downloads)
                                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11
                            }
                            GhostButton {
                                theme: root.theme; buttonHeight: 32; cornerRadius: 8; iconName: "sliders"; pixelSize: 11
                                text: root.theme ? root.theme.tr("disc_versions") : "Versiones"
                                onClicked: {
                                    root.selectedHitForVersions = modelData
                                    if (root.controller) root.controller.load_project_versions(modelData.project_id, root.loaderFilter, root.versionFilter)
                                }
                            }
                            GhostButton {
                                theme: root.theme; variant: "primary"; buttonHeight: 32; cornerRadius: 8; iconName: "download"; pixelSize: 11; horizontalPadding: 13
                                text: modelData.project_type === "modpack" ? (root.theme ? root.theme.tr("new_instance") : "Nueva") : (root.theme ? root.theme.tr("disc_install") : "Instalar")
                                onClicked: if (root.controller) root.controller.install_discover_item(root.instancesModel ? root.instancesModel.selected_id : "", modelData.project_id, modelData.title, modelData.project_type || root.projectType, modelData.icon_url || "", root.instancesModel && root.instancesModel.selected_loader.length > 0 ? root.instancesModel.selected_loader : root.loaderFilter, root.instancesModel && root.instancesModel.selected_version.length > 0 ? root.instancesModel.selected_version : root.versionFilter, "")
                            }
                        }
                    }
                }
            }
        }
    }

    // Modal de Versiones usando ModalShell LEGO (click fuera/Esc/X)
    ModalShell {
        theme: root.theme
        isOpen: root.selectedHitForVersions !== null
        modalWidth: 520
        modalMaxHeight: 460
        title: root.selectedHitForVersions ? (root.selectedHitForVersions.title || "") : ""
        subtitle: "Selecciona una versión específica para instalar"
        headerIcon: "sliders"
        onCloseRequested: root.selectedHitForVersions = null

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(320, Math.max(120, contentHeight))
            clip: true
            spacing: 6
            model: root.versionsList
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width; height: 50; radius: 10
                color: root.theme ? root.theme.bgCard : "#171b23"; border.width: 1; border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                        Text { Layout.fillWidth: true; text: modelData.version_number || modelData.name || ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold; elide: Text.ElideRight }
                        Text { Layout.fillWidth: true; text: (modelData.loaders || []).join(", ") + " · " + (modelData.game_versions || []).slice(0, 3).join(", "); color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; elide: Text.ElideRight }
                    }
                    GhostButton {
                        theme: root.theme; variant: "primary"; buttonHeight: 30; cornerRadius: 8; pixelSize: 11
                        text: root.theme ? root.theme.tr("disc_install") : "Instalar"
                        onClicked: {
                            if (root.controller && root.selectedHitForVersions) {
                                root.controller.install_discover_item(root.instancesModel ? root.instancesModel.selected_id : "", root.selectedHitForVersions.project_id, root.selectedHitForVersions.title, root.selectedHitForVersions.project_type || root.projectType, root.selectedHitForVersions.icon_url || "", root.loaderFilter, root.versionFilter, modelData.id || "")
                            }
                            root.selectedHitForVersions = null
                        }
                    }
                }
            }
        }
    }
}
