pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller
    property string selectedVendor: "all"
    property int selectedMajor: 21
    property string selectedPkgType: "jdk"
    property string selectedStatus: "ga"
    property string searchFilter: ""

    modalWidth: 880
    modalMaxHeight: 640
    modalHeight: Math.min(root.height > 80 ? (root.height - 52) : 620, 620)
    title: root.theme ? root.theme.tr("java_mgr_title") : ""
    subtitle: root.theme ? root.theme.tr("java_mgr_sub") : ""
    headerIcon: "cpu"
    onCloseRequested: root.isOpen = false

    headerExtra: [
        GhostButton {
            theme: root.theme
            buttonHeight: 32
            cornerRadius: 9
            iconName: (root.controller && root.controller.is_loading_java_catalog) ? "loader" : "refresh"
            pixelSize: 11
            text: root.theme ? root.theme.tr("java_mgr_refresh") : ""
            onClicked: {
                if (root.controller) {
                    root.controller.fetch_java_catalog()
                    root.refreshBuilds()
                }
            }
        }
    ]

    readonly property var catalogData: {
        try { return JSON.parse(controller ? controller.java_catalog_json : "null") }
        catch (e) { return null }
    }
    readonly property var vendorsList: (catalogData && catalogData.vendors) ? catalogData.vendors : [
        { id: "temurin", name: "Eclipse Temurin", vendor: "Eclipse Adoptium" },
        { id: "zulu", name: "Azul Zulu", vendor: "Azul Systems" },
        { id: "corretto", name: "Amazon Corretto", vendor: "Amazon AWS" },
        { id: "liberica", name: "BellSoft Liberica", vendor: "BellSoft" },
        { id: "microsoft", name: "Microsoft OpenJDK", vendor: "Microsoft" },
        { id: "graalvm_community", name: "GraalVM Community", vendor: "Oracle Labs" },
        { id: "oracle_open_jdk", name: "Oracle OpenJDK", vendor: "Oracle" },
        { id: "sap_machine", name: "SapMachine", vendor: "SAP" },
        { id: "semeru", name: "IBM Semeru", vendor: "IBM" }
    ]
    readonly property var majorTree: {
        if (catalogData && catalogData.major_tree && catalogData.major_tree.length > 0) {
            return catalogData.major_tree
        }
        return [
            { major: 27, term_of_support: "STS", release_status: "ga", versions: [] },
            { major: 26, term_of_support: "STS", release_status: "ga", versions: [] },
            { major: 25, term_of_support: "LTS", release_status: "ga", versions: [] },
            { major: 24, term_of_support: "STS", release_status: "ga", versions: [] },
            { major: 23, term_of_support: "STS", release_status: "ga", versions: [] },
            { major: 22, term_of_support: "STS", release_status: "ga", versions: [] },
            { major: 21, term_of_support: "LTS", release_status: "ga", versions: [] },
            { major: 17, term_of_support: "LTS", release_status: "ga", versions: [] },
            { major: 11, term_of_support: "LTS", release_status: "ga", versions: [] },
            { major: 8,  term_of_support: "LTS", release_status: "ga", versions: [] }
        ]
    }
    readonly property var rawBuilds: {
        try { return JSON.parse(controller ? controller.java_builds_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var filteredBuilds: {
        var q = root.searchFilter.trim().toLowerCase()
        if (q.length === 0) return rawBuilds
        var out = []
        for (var i = 0; i < rawBuilds.length; i++) {
            var b = rawBuilds[i]
            if ((b.java_version || "").toLowerCase().indexOf(q) >= 0
                || (b.distribution_label || "").toLowerCase().indexOf(q) >= 0
                || (b.filename || "").toLowerCase().indexOf(q) >= 0) {
                out.push(b)
            }
        }
        return out
    }

    function refreshBuilds() {
        if (!root.controller) return
        root.controller.fetch_java_builds(root.selectedVendor, root.selectedMajor, root.selectedPkgType, root.selectedStatus)
    }

    onIsOpenChanged: {
        if (isOpen && controller) {
            if (!catalogData) controller.fetch_java_catalog()
            refreshBuilds()
        }
    }

    // Barra superior de filtros desplegables (Proveedor, Paquete, Canal, Búsqueda)
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 2
            spacing: 4
            Text { text: root.theme ? root.theme.tr("java_mgr_vendor_caps") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.weight: Font.Bold }
            GlassSelect {
                Layout.fillWidth: true
                theme: root.theme
                controlHeight: 34
                currentValue: root.selectedVendor
                options: {
                    var opts = [{ value: "all", label: root.theme ? root.theme.tr("java_mgr_all_vendors") : "", badge: "" + root.vendorsList.length }]
                    for (var i = 0; i < root.vendorsList.length; i++) {
                        var v = root.vendorsList[i]
                        opts.push({ value: v.id, label: v.name, badge: "" })
                    }
                    return opts
                }
                onValueSelected: function(v) { root.selectedVendor = v; root.refreshBuilds() }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1.5
            spacing: 4
            Text { text: root.theme ? root.theme.tr("java_mgr_pkg_caps") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.weight: Font.Bold }
            GlassSelect {
                Layout.fillWidth: true
                theme: root.theme
                controlHeight: 34
                currentValue: root.selectedPkgType
                options: [
                    { value: "jdk", label: root.theme ? root.theme.tr("java_mgr_pkg_jdk") : "", badge: "REC" },
                    { value: "jre", label: root.theme ? root.theme.tr("java_mgr_pkg_jre") : "", badge: "" },
                    { value: "all", label: root.theme ? root.theme.tr("java_mgr_pkg_all") : "", badge: "" }
                ]
                onValueSelected: function(v) { root.selectedPkgType = v; root.refreshBuilds() }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1.3
            spacing: 4
            Text { text: root.theme ? root.theme.tr("java_mgr_chan_caps") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.weight: Font.Bold }
            GlassSelect {
                Layout.fillWidth: true
                theme: root.theme
                controlHeight: 34
                currentValue: root.selectedStatus
                options: [
                    { value: "ga", label: root.theme ? root.theme.tr("java_mgr_chan_ga") : "", badge: "" },
                    { value: "ea", label: root.theme ? root.theme.tr("java_mgr_chan_ea") : "", badge: "EA" },
                    { value: "all", label: root.theme ? root.theme.tr("java_mgr_chan_all") : "", badge: "" }
                ]
                onValueSelected: function(v) { root.selectedStatus = v; root.refreshBuilds() }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 2
            spacing: 4
            Text { text: root.theme ? root.theme.tr("java_mgr_filter_caps") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 9; font.weight: Font.Bold }
            GlassInput {
                Layout.fillWidth: true
                theme: root.theme
                boxHeight: 34
                leftIcon: "search"
                placeholderText: root.theme ? root.theme.tr("java_mgr_filter_ph") : ""
                text: root.searchFilter
                onEdited: function(v) { root.searchFilter = v }
            }
        }
    }

    // Cuerpo dividido: Árbol de versiones mayores a la izquierda + Lista completa de builds a la derecha
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 14

        // Árbol de versiones Java actuales
        Rectangle {
            Layout.preferredWidth: 215
            Layout.fillHeight: true
            radius: 11
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                Text {
                    Layout.leftMargin: 4
                    text: root.theme ? root.theme.trFmt("java_mgr_tree_caps", root.majorTree.length) : ""
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: root.majorTree
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        id: majNode
                        required property var modelData
                        width: ListView.view.width - 4
                        height: 44
                        radius: 8
                        readonly property bool act: root.selectedMajor === modelData.major
                        readonly property bool isLts: (modelData.term_of_support || "").toUpperCase() === "LTS"
                        readonly property bool isEa: (modelData.release_status || "").toLowerCase() === "ea"

                        color: act
                            ? (root.theme ? root.theme.accentSoft : "#2210b981")
                            : (majArea.containsMouse ? "#12ffffff" : "transparent")
                        border.width: act ? 1 : 0
                        border.color: root.theme ? root.theme.accentBorder : "#5510b981"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: "Java " + majNode.modelData.major
                                    color: majNode.act ? "#ffffff" : "#e2e7ef"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    visible: (majNode.modelData.versions || []).length > 0
                                    text: (majNode.modelData.versions && majNode.modelData.versions.length > 0)
                                        ? (root.theme ? root.theme.trFmt("java_mgr_latest_prefix", majNode.modelData.versions[0]) : "")
                                        : ""
                                    color: "#6b7280"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                visible: majNode.isLts || majNode.isEa
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: badgeLbl.implicitWidth + 10
                                radius: 5
                                color: majNode.isEa ? "#22f59e0b" : (root.theme ? root.theme.accentSoft : "#2210b981")
                                Text {
                                    id: badgeLbl
                                    anchors.centerIn: parent
                                    text: majNode.isEa ? "EA" : "LTS"
                                    color: majNode.isEa ? "#fbbf24" : (root.theme ? root.theme.accent : "#10b981")
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }
                        }

                        MouseArea {
                            id: majArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedMajor = majNode.modelData.major
                                root.refreshBuilds()
                            }
                        }
                    }
                }
            }
        }

        // Lista de paquetes/builds descargables
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 11
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: root.theme ? root.theme.trFmt("java_mgr_pkgs_avail", root.selectedMajor, root.filteredBuilds.length) : ""
                        color: "#f4f6f9"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                    Text {
                        visible: root.controller && root.controller.is_loading_java_builds
                        text: root.theme ? root.theme.tr("java_mgr_querying") : ""
                        color: root.theme ? root.theme.accent : "#10b981"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                    }
                }

                ListView {
                    visible: root.filteredBuilds.length > 0 && !(root.controller && root.controller.is_loading_java_builds)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.filteredBuilds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Rectangle {
                        id: buildCard
                        required property var modelData
                        width: ListView.view.width - 6
                        height: 60
                        radius: 9
                        color: buildArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : "#0cffffff"
                        border.width: 1
                        border.color: buildArea.containsMouse
                            ? (root.theme ? root.theme.rgba(root.theme.accent, 0.38) : "#4410b981")
                            : "#12ffffff"

                        MouseArea { id: buildArea; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: (buildCard.modelData.distribution_label || buildCard.modelData.distribution || "Java") + " " + (buildCard.modelData.java_version || "")
                                        color: "#f4f6f9"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                    Rectangle {
                                        Layout.preferredHeight: 17
                                        Layout.preferredWidth: ptTxt.implicitWidth + 10
                                        radius: 4
                                        color: root.theme ? root.theme.accentSoft : "#2210b981"
                                        Text {
                                            id: ptTxt
                                            anchors.centerIn: parent
                                            text: (buildCard.modelData.package_type || "jdk").toUpperCase()
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                    Rectangle {
                                        visible: (buildCard.modelData.release_status || "") === "ea"
                                        Layout.preferredHeight: 17
                                        Layout.preferredWidth: eaTxt.implicitWidth + 10
                                        radius: 4
                                        color: "#22f59e0b"
                                        Text {
                                            id: eaTxt
                                            anchors.centerIn: parent
                                            text: "EA"
                                            color: "#fbbf24"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: buildCard.modelData.filename || ""
                                    color: "#9ca3af"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                }
                            }

                            GhostButton {
                                theme: root.theme
                                variant: "accent_subtle"
                                buttonHeight: 32
                                cornerRadius: 8
                                pixelSize: 11
                                horizontalPadding: 13
                                enabledButton: !(root.controller && root.controller.is_downloading_java)
                                iconName: (root.controller && root.controller.is_downloading_java) ? "loader" : "download"
                                text: (root.controller && root.controller.is_downloading_java) ? (root.theme ? root.theme.tr("installing_short") : "") : (root.theme ? root.theme.tr("java_mgr_install") : "")
                                onClicked: {
                                    if (root.controller) {
                                        root.controller.install_java_build(JSON.stringify(buildCard.modelData))
                                    }
                                }
                            }
                        }
                    }
                }

                // Empty / Loading State
                ColumnLayout {
                    visible: root.filteredBuilds.length === 0 || (root.controller && root.controller.is_loading_java_builds)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Item { Layout.fillHeight: true }
                    GhosttyMascot {
                        Layout.alignment: Qt.AlignHCenter
                        theme: root.theme
                        size: "sm"
                        mood: (root.controller && root.controller.is_loading_java_builds) ? "loading" : "idle"
                        showFrame: false
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: (root.controller && root.controller.is_loading_java_builds)
                            ? (root.theme ? root.theme.trFmt("java_mgr_querying_builds", root.selectedMajor) : "")
                            : (root.theme ? root.theme.tr("java_mgr_empty") : "")
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
