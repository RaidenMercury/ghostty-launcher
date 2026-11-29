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
    property string loaderFilter: (instancesModel && instancesModel.selected_loader.length > 0 && instancesModel.selected_loader.toLowerCase() !== "horizon") ? instancesModel.selected_loader : "all"
    property string versionFilter: instancesModel && instancesModel.selected_version.length > 0 ? instancesModel.selected_version : "all"
    property string sortBy: "downloads"
    property var selectedHitForVersions: null

    readonly property var hits: {
        try { return JSON.parse(controller ? controller.discover_hits_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var versionsList: {
        if (controller && controller.is_loading_versions) return []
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

    function installItem(projectId, title, projectType, iconUrl, versionId) {
        if (!root.controller) return
        var targetType = projectType || root.projectType
        var selectedId = root.instancesModel ? root.instancesModel.selected_id : ""
        if (targetType !== "modpack" && selectedId.length === 0) {
            root.controller.show_toast(
                root.theme ? root.theme.tr("disc_no_instance_title") : "Selecciona una estancia",
                root.theme ? root.theme.tr("disc_no_instance_msg") : "Crea o selecciona una estancia antes de instalar contenido."
            )
            return
        }
        root.controller.install_discover_item(selectedId, projectId, title, targetType, iconUrl || "", root.loaderFilter, root.versionFilter, versionId || "")
    }

    Component.onCompleted: if (visible) runSearch()
    onVisibleChanged: if (visible && hits.length === 0) runSearch()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        // Row 1: Provider tabs + Content Type tabs (SegmentedControl unificado, cero saltos al hacer clic)
        Flow {
            Layout.fillWidth: true
            spacing: 10

            SegmentedControl {
                theme: root.theme
                controlHeight: 34
                cornerRadius: 10
                equalWidths: false
                fontPixelSize: 12
                currentValue: root.provider
                options: [
                    { id: "modrinth",   label: "Modrinth",   icon: "compass" },
                    { id: "curseforge", label: "CurseForge", icon: "star" },
                    { id: "ftb",        label: "FTB",        icon: "package" }
                ]
                onSelected: function(v) { root.provider = v; root.runSearch() }
            }

            SegmentedControl {
                theme: root.theme
                controlHeight: 34
                cornerRadius: 10
                equalWidths: false
                fontPixelSize: 12
                currentValue: root.projectType
                options: [
                    { id: "mod",          label: root.theme ? root.theme.tr("disc_mods") : "Mods",          icon: "package" },
                    { id: "modpack",      label: root.theme ? root.theme.tr("modpacks") : "Modpacks",       icon: "layers" },
                    { id: "resourcepack", label: root.theme ? root.theme.tr("disc_textures") : "Texturas",  icon: "image" },
                    { id: "shader",       label: root.theme ? root.theme.tr("disc_shaders") : "Shaders",    icon: "sparkles" }
                ]
                onSelected: function(v) { root.projectType = v; root.runSearch() }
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
                placeholderText: root.theme ? root.theme.trFmt("disc_search_ph", root.provider.toUpperCase()) : ""
                onEdited: function(v) { root.query = v }
                onAccepted: root.runSearch()
            }
            GhostButton {
                theme: root.theme; buttonHeight: 36; iconName: "search"; text: root.theme ? root.theme.tr("disc_search_btn") : ""
                onClicked: root.runSearch()
            }
            Item { Layout.fillWidth: true }
            Text {
                visible: root.provider === "curseforge"
                text: root.theme ? root.theme.tr("disc_powered_cf") : "Powered by CurseForge"
                color: "#9ca3af"
                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                font.pixelSize: 11
            }
        }

        // Row 3: GlassSelect Filters + Count
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text { text: root.theme ? root.theme.tr("disc_loader_caps") : ""; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
            GlassSelect {
                theme: root.theme; compact: true; controlHeight: 32
                currentValue: root.loaderFilter
                options: [
                    { value: "all", label: root.theme ? root.theme.tr("all") : "", badge: "" },
                    { value: "fabric", label: "Fabric", badge: "" },
                    { value: "neoforge", label: "NeoForge", badge: "" },
                    { value: "forge", label: "Forge", badge: "" },
                    { value: "quilt", label: "Quilt", badge: "" }
                ]
                onValueSelected: function(v) { root.loaderFilter = v; root.runSearch() }
            }

            Text { text: root.theme ? root.theme.tr("disc_mcver_caps") : ""; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
            GlassSelect {
                theme: root.theme; compact: true; controlHeight: 32
                currentValue: root.versionFilter
                options: {
                    var arr = [{ value: "all", label: root.theme ? root.theme.tr("disc_all_vers") : "", badge: "" }]
                    if (root.instancesModel && root.instancesModel.selected_version.length > 0) {
                        arr.push({ value: root.instancesModel.selected_version, label: root.instancesModel.selected_version, badge: root.theme ? root.theme.tr("disc_active_badge") : "" })
                    }
                    arr.push({ value: "1.21.4", label: "1.21.4", badge: "" }, { value: "1.21.1", label: "1.21.1", badge: "" }, { value: "1.20.1", label: "1.20.1", badge: "" })
                    return arr
                }
                onValueSelected: function(v) { root.versionFilter = v; root.runSearch() }
            }

            Text { text: root.theme ? root.theme.tr("disc_sort_caps") : ""; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
            GlassSelect {
                theme: root.theme; compact: true; controlHeight: 32
                currentValue: root.sortBy
                options: [
                    { value: "downloads", label: root.theme ? root.theme.tr("disc_sort_downloads") : "", badge: "" },
                    { value: "relevance", label: root.theme ? root.theme.tr("disc_sort_relevance") : "", badge: "" },
                    { value: "newest",    label: root.theme ? root.theme.tr("disc_sort_updated") : "", badge: "" }
                ]
                onValueSelected: function(v) { root.sortBy = v; root.runSearch() }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.theme ? root.theme.trFmt("disc_resources_count", root.hits.length, root.provider.toUpperCase()) : ""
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

                // Aviso CurseForge API Key faltante
                Rectangle {
                    visible: root.controller && root.controller.discover_notice === "curseforge_no_key"
                    Layout.fillWidth: true
                    Layout.preferredHeight: cfWarnRow.implicitHeight + 24
                    radius: 11
                    color: "#1cf59e0b"
                    border.width: 1
                    border.color: "#55f59e0b"

                    RowLayout {
                        id: cfWarnRow
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12
                        Icon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; size: 18; name: "alert"; color: "#fbbf24" }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: root.theme ? root.theme.tr("disc_cf_title") : ""; color: "#fef3c7"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold }
                            Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("disc_cf_desc") : ""; color: "#fde68a"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                        }
                        GhostButton {
                            theme: root.theme; variant: "accent_subtle"; buttonHeight: 30; cornerRadius: 8; pixelSize: 11; text: root.theme ? root.theme.tr("disc_use_modrinth") : ""
                            onClicked: { root.provider = "modrinth"; root.runSearch() }
                        }
                    }
                }

                // Estado cargando
                ColumnLayout {
                    visible: root.hits.length === 0 && !!(root.controller && root.controller.is_searching_discover)
                    Layout.fillWidth: true
                    Layout.topMargin: 32
                    spacing: 10
                    GhosttyMascot { Layout.alignment: Qt.AlignHCenter; theme: root.theme; size: "md"; mood: "launching"; showFrame: false }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.theme ? root.theme.tr("disc_loading") : "Buscando en el catálogo..."
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12
                    }
                }

                // Estado vacío / sin conexión
                ColumnLayout {
                    visible: root.hits.length === 0 && !(root.controller && root.controller.is_searching_discover) && !(root.controller && root.controller.discover_notice.length > 0)
                    Layout.fillWidth: true
                    Layout.topMargin: 32
                    spacing: 10
                    GhosttyMascot { Layout.alignment: Qt.AlignHCenter; theme: root.theme; size: "md"; mood: "idle"; showFrame: false }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.theme ? root.theme.tr("disc_empty") : ""
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12
                    }
                    GhostButton {
                        Layout.alignment: Qt.AlignHCenter
                        theme: root.theme; buttonHeight: 32; iconName: "refresh"; text: root.theme ? root.theme.tr("disc_retry") : ""
                        onClicked: root.runSearch()
                    }
                }

                // CATÁLOGO UNIFICADO (sin duplicar tarjetas ni saturar botones)
                RowLayout {
                    visible: root.hits.length > 0 && !(root.controller && root.controller.discover_notice === "curseforge_no_key")
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: root.theme ? root.theme.tr("disc_popular_picks") : ""
                        color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: root.instancesModel && root.instancesModel.selected_name.length > 0
                        text: root.theme ? root.theme.trFmt("disc_dest", root.instancesModel ? root.instancesModel.selected_name : "") : ""
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11
                    }
                }

                Repeater {
                    model: root.hits
                    delegate: Rectangle {
                        id: hitRowCard
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        radius: 11
                        color: hitRowArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23")
                        border.width: 1
                        border.color: hitRowArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#4410b981") : (root.theme ? root.theme.borderHairline : "#0fffffff")
                        Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                        Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                        MouseArea {
                            id: hitRowArea
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedHitForVersions = hitRowCard.modelData
                                if (root.controller) root.controller.load_project_versions(hitRowCard.modelData.project_id, root.loaderFilter, root.versionFilter)
                            }
                        }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 13; anchors.rightMargin: 13; spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: 10
                                color: root.theme ? root.theme.bgElevated : "#1d222c"
                                border.width: 1; border.color: root.theme ? root.theme.borderSubtle : "#14ffffff"
                                clip: true
                                Image {
                                    id: discHitImg
                                    anchors.fill: parent; anchors.margins: 2
                                    source: hitRowCard.modelData.icon_url || ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }
                                Icon {
                                    anchors.centerIn: parent; width: 18; height: 18
                                    name: (hitRowCard.modelData.project_type === "shader") ? "sparkles" : ((hitRowCard.modelData.project_type === "resourcepack") ? "image" : ((hitRowCard.modelData.project_type === "modpack") ? "layers" : "package"))
                                    color: root.theme ? root.theme.accent : "#10b981"
                                    opacity: 0.72
                                    visible: discHitImg.status !== Image.Ready
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text { text: hitRowCard.modelData.title || ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight }
                                    Rectangle {
                                        visible: hitRowCard.index < 3 && root.query.trim().length === 0
                                        Layout.preferredHeight: 18
                                        Layout.preferredWidth: featBadgeTxt.implicitWidth + 10
                                        radius: 5
                                        color: root.theme ? root.theme.accentSoft : "#2210b981"
                                        border.width: 1
                                        border.color: root.theme ? root.theme.accentBorder : "#5510b981"
                                        Text {
                                            id: featBadgeTxt
                                            anchors.centerIn: parent
                                            text: "★ " + (root.theme ? root.theme.tr("disc_featured_tag") : "")
                                            color: root.theme ? root.theme.accentHover : "#6ee7b7"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 9; font.weight: Font.Bold
                                        }
                                    }
                                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.trFmt("disc_by_author", hitRowCard.modelData.author || "") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight }
                                }
                                Text { Layout.fillWidth: true; text: hitRowCard.modelData.description || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight }
                            }
                            Text {
                                text: root.formatDl(hitRowCard.modelData.downloads) + (root.theme ? root.theme.tr("disc_dl_short") : "")
                                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11
                            }
                            GhostButton {
                                theme: root.theme; compact: true; variant: "subtle"; buttonHeight: 30; cornerRadius: 8; iconName: "sliders"; pixelSize: 11
                                tooltipText: root.theme ? root.theme.tr("disc_versions") : ""
                                onClicked: {
                                    root.selectedHitForVersions = hitRowCard.modelData
                                    if (root.controller) root.controller.load_project_versions(hitRowCard.modelData.project_id, root.loaderFilter, root.versionFilter)
                                }
                            }
                            GhostButton {
                                theme: root.theme; variant: "accent_subtle"; buttonHeight: 30; cornerRadius: 8; iconName: "download"; pixelSize: 11; horizontalPadding: 12
                                text: hitRowCard.modelData.project_type === "modpack" ? (root.theme ? root.theme.tr("new_instance") : "") : (root.theme ? root.theme.tr("disc_install") : "")
                                onClicked: root.installItem(hitRowCard.modelData.project_id, hitRowCard.modelData.title, hitRowCard.modelData.project_type, hitRowCard.modelData.icon_url, "")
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
        subtitle: root.theme ? root.theme.tr("disc_ver_modal_sub") : ""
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
                            if (root.selectedHitForVersions) {
                                root.installItem(root.selectedHitForVersions.project_id, root.selectedHitForVersions.title, root.selectedHitForVersions.project_type, root.selectedHitForVersions.icon_url, modelData.id || "")
                            }
                            root.selectedHitForVersions = null
                        }
                    }
                }
            }
        }
    }
}
