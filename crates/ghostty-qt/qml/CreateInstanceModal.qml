import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property var controller
    property bool isOpen: false

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    z: 115
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

    property string instName: ""
    property string selectedLoader: "fabric"
    property string selectedMcVersion: "1.21.4"
    property string versionFilter: "release" // "release" | "snapshot" | "all"
    property string versionSearch: ""
    property bool versionDropdownOpen: false
    property int ramGb: 4
    property string jvmArgs: "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200"
    property string preLaunch: ""
    property bool showAdvanced: false

    readonly property var mojangVersions: {
        try {
            var arr = JSON.parse(controller ? controller.mojang_versions_json : "[]")
            if (arr.length > 0) return arr
        } catch (e) {}
        return [
            { id: "1.21.4", type: "release" },
            { id: "1.21.1", type: "release" },
            { id: "1.20.4", type: "release" },
            { id: "1.20.1", type: "release" },
            { id: "1.19.4", type: "release" },
            { id: "1.18.2", type: "release" },
            { id: "1.16.5", type: "release" },
            { id: "1.12.2", type: "release" },
            { id: "1.8.9", type: "release" },
            { id: "1.7.10", type: "release" },
            { id: "1.0", type: "release" }
        ]
    }

    readonly property var filteredVersions: {
        var out = []
        var q = versionSearch.trim().toLowerCase()
        for (var i = 0; i < mojangVersions.length; i++) {
            var v = mojangVersions[i]
            var vType = v.type || v.version_type || "release"
            if (versionFilter === "release" && vType !== "release") continue
            if (versionFilter === "snapshot" && vType === "release") continue
            if (q.length > 0 && (v.id || "").toLowerCase().indexOf(q) < 0) continue
            out.push({ id: v.id, type: vType })
        }
        return out
    }

    readonly property var horizonStatus: {
        try {
            return JSON.parse(controller ? controller.horizon_status_json : "null")
        } catch (e) {
            return null
        }
    }

    onVisibleChanged: {
        if (visible && controller) {
            controller.fetch_mojang_versions()
            controller.fetch_horizon_status()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#b806080c"
        MouseArea {
            anchors.fill: parent
            onClicked: root.isOpen = false
        }
    }

    Item {
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 680)
        height: Math.min(parent.height - 36, 590)
        scale: root.isOpen ? 1.0 : 0.965
        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

        SoftGlow {
            anchors.fill: parent
            shadowOnly: true
            radius: 20
            shadowBlur: 0.9
            shadowColor: "#e6000000"
            shadowOffsetY: 14
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#29ffffff"
            clip: true

            // Consume internal clicks so misclicks never dismiss the modal
            MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Column {
                    Layout.fillWidth: true
                    Text {
                        text: root.theme ? root.theme.tr("create_title") : "CREAR NUEVA ESTANCIA"
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 20
                        font.bold: true
                    }
                    Text {
                        text: root.theme ? root.theme.tr("create_sub") : "Configura el motor, versión de Minecraft y memoria RAM dedicada"
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                    }
                }
                MouseArea {
                    width: 32; height: 32
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.isOpen = false
                    Icon { anchors.centerIn: parent; width: 14; height: 14; name: "x"; color: "#9ca3af" }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: "#1affffff" }

            // Name Field
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5
                Text { text: root.theme ? root.theme.tr("create_name_caps") : "NOMBRE DE LA ESTANCIA"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }
                TextField {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    text: root.instName
                    placeholderText: root.theme ? root.theme.tr("create_name_ph") : "ej. Survival Técnico 1.21, Cobblemon, PvP..."
                    placeholderTextColor: "#6b7280"
                    color: "#f3f4f6"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 13
                    onTextChanged: root.instName = text
                    background: Rectangle { radius: 10; color: "#0bffffff"; border.width: 1; border.color: parent.activeFocus ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff" }
                }
            }

            // Loader Grid (6 options)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Text { text: root.theme ? root.theme.tr("create_loader_caps") : "MODLOADER / MOTOR"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: [
                            { id: "vanilla", label: "Vanilla", subKey: "loader_vanilla_desc" },
                            { id: "fabric", label: "Fabric", subKey: "loader_fabric_desc" },
                            { id: "quilt", label: "Quilt", subKey: "loader_quilt_desc" },
                            { id: "neoforge", label: "NeoForge", subKey: "loader_neoforge_desc" },
                            { id: "forge", label: "Forge", subKey: "loader_forge_desc" },
                            { id: "horizon", label: "Horizon Rust", subKey: "loader_horizon_desc" }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 52
                            radius: 10
                            readonly property bool active: root.selectedLoader === modelData.id
                            color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.20) : "#2210b981") : "#0bffffff"
                            border.width: 1
                            border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.theme ? root.theme.tr(modelData.subKey) : ""
                                    color: "#9ca3af"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 10
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedLoader = modelData.id
                                    if (modelData.id === "horizon" && root.horizonStatus && root.horizonStatus.target_mc_version) {
                                        root.selectedMcVersion = root.horizonStatus.target_mc_version
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Version Selector OR Horizon Status
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // Standard Mojang Versions (Dropdown selector + Searchable virtualized ListView with ALL versions)
                ColumnLayout {
                    visible: root.selectedLoader !== "horizon"
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.theme ? root.theme.tr("create_version_caps") : "VERSIÓN DE MINECRAFT"
                            color: "#f3f4f6"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Row {
                            spacing: 4
                            Repeater {
                                model: [
                                    { id: "release", key: "create_releases" },
                                    { id: "snapshot", key: "create_snapshots" },
                                    { id: "all", key: "create_all_vers" }
                                ]
                                delegate: Rectangle {
                                    height: 24; width: Math.max(68, vFiltTxt.implicitWidth + 18); radius: 6
                                    readonly property bool active: root.versionFilter === modelData.id
                                    color: active ? (root.theme ? root.theme.accent : "#10b981") : "#0bffffff"
                                    Text { id: vFiltTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr(modelData.key) : modelData.id; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: active }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.versionFilter = modelData.id }
                                }
                            }
                        }
                    }

                    // Dropdown Trigger Row
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        height: 40
                        radius: 10
                        color: "#0bffffff"
                        border.width: 1
                        border.color: root.versionDropdownOpen ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: root.selectedMcVersion
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Rectangle {
                                height: 18
                                width: vTypeBadge.implicitWidth + 12
                                radius: 5
                                color: root.theme ? root.theme.rgba(root.theme.accent, 0.18) : "#2210b981"
                                Text {
                                    id: vTypeBadge
                                    anchors.centerIn: parent
                                    text: root.filteredVersions.length + ((root.theme && root.theme.language === "en") ? " available" : " disponibles")
                                    color: root.theme ? root.theme.accent : "#10b981"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Icon {
                                Layout.preferredWidth: 13
                                Layout.preferredHeight: 13
                                width: 13; height: 13
                                name: root.versionDropdownOpen ? "chevron-up" : "chevron-down"
                                color: "#9ca3af"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.versionDropdownOpen = !root.versionDropdownOpen
                        }
                    }

                    // Expandable Searchable ListView (virtualized for all 800+ Mojang versions!)
                    Rectangle {
                        visible: root.versionDropdownOpen
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: "#090c11"
                        border.width: 1
                        border.color: "#24ffffff"
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 6

                            TextField {
                                Layout.fillWidth: true
                                placeholderText: root.theme ? root.theme.tr("create_filter_ver_ph") : "Filtrar versión..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 11
                                text: root.versionSearch
                                onTextChanged: root.versionSearch = text
                                background: Rectangle { height: 28; radius: 7; color: "#0dffffff"; border.width: 1; border.color: "#1fffffff" }
                            }

                            ListView {
                                id: verListView
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 2
                                model: root.filteredVersions

                                delegate: Rectangle {
                                    width: verListView.width
                                    height: 30
                                    radius: 7
                                    readonly property bool active: root.selectedMcVersion === modelData.id
                                    color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#2210b981") : (verRowArea.containsMouse ? "#12ffffff" : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.id
                                            color: active ? (root.theme ? root.theme.accent : "#10b981") : "#f3f4f6"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.pixelSize: 12
                                            font.bold: active
                                        }
                                        Text {
                                            text: (modelData.type || "release").toUpperCase()
                                            color: modelData.type === "release" ? "#10b981" : "#9ca3af"
                                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                                            font.pixelSize: 9
                                        }
                                    }

                                    MouseArea {
                                        id: verRowArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedMcVersion = modelData.id
                                            root.versionDropdownOpen = false
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { visible: !root.versionDropdownOpen; Layout.fillHeight: true }
                }

                // Horizon Engine Panel
                Rectangle {
                    visible: root.selectedLoader === "horizon"
                    anchors.fill: parent
                    radius: 12
                    color: "#0bffffff"
                    border.width: 1
                    border.color: "#1fffffff"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: (root.theme ? root.theme.tr("horizon_engine_badge") : "Motor Nativo Horizon Rust") + " (" + (root.horizonStatus ? root.horizonStatus.release_tag : "latest") + ")"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Rectangle {
                                height: 28; width: Math.max(140, horSetupTxt.implicitWidth + 28); radius: 7
                                color: root.theme ? root.theme.accent : "#10b981"
                                Text {
                                    id: horSetupTxt
                                    anchors.centerIn: parent
                                    text: (root.controller && root.controller.is_preparing_horizon)
                                        ? (root.theme ? root.theme.tr("horizon_preparing") : "Preparando...")
                                        : (root.theme ? root.theme.tr("horizon_setup") : "Configurar")
                                    color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.prepare_horizon_runtime(true, false)
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.horizonStatus
                                ? (root.horizonStatus.ready_state.toUpperCase() + " · Target MC: " + root.horizonStatus.target_mc_version + " · Java " + root.horizonStatus.required_java_major)
                                : (root.theme ? root.theme.tr("horizon_warning") : "")
                            color: "#9ca3af"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            // RAM Slider
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: root.theme ? root.theme.tr("create_ram_caps") : "MEMORIA RAM ASIGNADA"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Text { text: root.ramGb + " GB (" + (root.ramGb * 1024) + " MB)"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 12; font.bold: true }
                }
                Item {
                    id: createRamSlider
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    height: 22
                    readonly property real ratio: Math.max(0, Math.min(1, (root.ramGb - 2) / 14.0))

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter
                        color: "#1fffffff"
                        Rectangle {
                            width: parent.width * createRamSlider.ratio
                            height: parent.height
                            radius: 3
                            color: root.theme ? root.theme.accent : "#10b981"
                        }
                    }

                    Rectangle {
                        width: 16; height: 16; radius: 8
                        x: (parent.width - width) * createRamSlider.ratio
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.theme ? root.theme.accent : "#10b981"
                        border.width: 2
                        border.color: "#ffffff"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function updateVal(mx) {
                            var r = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                            root.ramGb = Math.round(2 + r * 14)
                        }
                        onPressed: function(mouse) { updateVal(mouse.x) }
                        onPositionChanged: function(mouse) { if (pressed) updateVal(mouse.x) }
                    }
                }
            }

            // Footer Buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 38
                    Layout.preferredWidth: Math.max(100, createCancelTxt.implicitWidth + 28)
                    height: 38; width: Math.max(100, createCancelTxt.implicitWidth + 28); radius: 10
                    color: "#0bffffff"; border.width: 1; border.color: "#1fffffff"
                    Text { id: createCancelTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("cancel") : "Cancelar"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.isOpen = false }
                }

                Item {
                    Layout.preferredHeight: 38
                    Layout.preferredWidth: Math.max(156, createSubmitTxt.implicitWidth + 28)
                    height: 38; width: Math.max(156, createSubmitTxt.implicitWidth + 28)

                    SoftGlow {
                        anchors.fill: parent
                        radius: 10
                        blurMax: 24
                        blurAmount: 0.85
                        glowColor: root.theme ? root.theme.accent : "#10b981"
                        glowOpacity: createSubmitArea.containsMouse ? 0.55 : 0.32
                    }

                    Rectangle {
                        anchors.fill: parent; radius: 10; clip: true
                        color: createSubmitArea.containsMouse ? (root.theme ? root.theme.accentHover : "#34d399") : (root.theme ? root.theme.accent : "#10b981")
                        border.width: 1; border.color: "#44ffffff"
                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 10; anchors.rightMargin: 10; height: 1; color: "#55ffffff" }
                        Text { id: createSubmitTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("create_btn") : "+ Crear Instancia"; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            id: createSubmitArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.controller) {
                                    var ver = root.selectedLoader === "horizon" && root.horizonStatus && root.horizonStatus.target_mc_version
                                        ? root.horizonStatus.target_mc_version
                                        : root.selectedMcVersion
                                    root.controller.create_instance_full(
                                        root.instName,
                                        ver,
                                        root.selectedLoader,
                                        "minecraft",
                                        root.ramGb * 1024,
                                        root.jvmArgs,
                                        root.preLaunch
                                    )
                                    root.instName = ""
                                    root.isOpen = false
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
