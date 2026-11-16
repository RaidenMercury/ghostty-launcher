import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller

    modalWidth: 580
    modalMaxHeight: 640
    modalHeight: Math.min(root.height > 80 ? (root.height - 52) : 640, Math.max(500, createFormCol.implicitHeight + 148))
    title: (root.theme ? root.theme.tr("create_inst_title") : "NUEVA INSTANCIA DE MINECRAFT").toUpperCase()
    subtitle: root.theme ? root.theme.tr("create_inst_sub") : "Configura versión oficial, Mod Loader y memoria inicial"
    headerIcon: "minecraft"
    isInstanceIcon: true
    onCloseRequested: root.isOpen = false

    property string instName: ""
    property string selectedLoader: "fabric"
    property string selectedVersion: "1.21.4"
    property string versionFilter: "releases" // "releases" | "snapshots" | "all"
    property int ramMb: 4096
    property string jvmArgs: "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200"
    property string preLaunch: ""

    readonly property var mojangVersions: {
        try {
            var arr = JSON.parse(controller ? controller.mojang_versions_json : "[]")
            return Array.isArray(arr) ? arr : []
        } catch (e) { return [] }
    }

    readonly property var filteredVersions: {
        var out = []
        for (var i = 0; i < mojangVersions.length; i++) {
            var v = mojangVersions[i]
            // Rust VersionEntry serializes version_type as "type" (#[serde(rename = "type")])
            var vtype = (v.type || v.version_type || "").toLowerCase()
            var isRel = vtype === "release"
            if (versionFilter === "releases" && !isRel) continue
            if (versionFilter === "snapshots" && isRel) continue
            out.push({
                value: v.id || "",
                label: (v.id || "") + (isRel ? " (release)" : " (" + (vtype || "snapshot") + ")"),
                badge: isRel ? "RELEASE" : "SNAP"
            })
        }
        if (out.length === 0) out.push({ value: "1.21.4", label: "1.21.4 (release)", badge: "RELEASE" })
        return out
    }

    onFilteredVersionsChanged: {
        if (filteredVersions.length > 0) {
            var found = false
            for (var i = 0; i < filteredVersions.length; i++) {
                if (filteredVersions[i].value === selectedVersion) { found = true; break }
            }
            if (!found || (selectedVersion === "1.21.4" && mojangVersions.length > 1)) {
                selectedVersion = filteredVersions[0].value
            }
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            createFlick.contentY = 0
            if (controller) {
                controller.fetch_mojang_versions()
                controller.fetch_horizon_status()
            }
        }
    }

    Flickable {
        id: createFlick
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: width
        contentHeight: createFormCol.implicitHeight + 4
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: createFormCol
            width: createFlick.width - 6
            spacing: 14

            // Nombre de la instancia
            ColumnLayout {
                Layout.fillWidth: true; spacing: 6
                Text { text: root.theme ? root.theme.tr("inst_name_label") : "Nombre de la Instancia"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Medium }
                GlassInput {
                    Layout.fillWidth: true; theme: root.theme; boxHeight: 38
                    placeholderText: root.theme ? root.theme.tr("inst_name_ph") : "ej. Survival Técnico 1.21, Mundo Hardcore..."
                    text: root.instName
                    onEdited: function(v) { root.instName = v }
                }
            }

            // Grid 3x2 Mod Loaders
            ColumnLayout {
                Layout.fillWidth: true; spacing: 6
                Text { text: root.theme ? root.theme.tr("modloader_label") : "Mod Loader"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Medium }
                GridLayout {
                    Layout.fillWidth: true; columns: 3; columnSpacing: 8; rowSpacing: 8
                    Repeater {
                        model: [
                            { id: "fabric",   name: "Fabric",         desc: "Ligero y modular" },
                            { id: "neoforge", name: "NeoForge",       desc: "Modding moderno" },
                            { id: "forge",    name: "Forge",          desc: "Clásico compatible" },
                            { id: "quilt",    name: "Quilt",          desc: "Comunitario" },
                            { id: "vanilla",  name: "Vanilla",        desc: "Oficial puro" },
                            { id: "horizon",  name: "Horizon (Rust)", desc: "Cliente nativo Rust" }
                        ]
                        delegate: Rectangle {
                            id: ldItemCard
                            required property var modelData
                            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 54; radius: 10
                            readonly property bool act: root.selectedLoader === modelData.id
                            color: act ? (root.theme ? root.theme.accentSoft : "#2210b981") : (ldArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                            border.width: act ? 1.5 : 1
                            border.color: act ? (root.theme ? root.theme.accentBorder : "#6610b981") : (ldArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#4410b981") : (root.theme ? root.theme.borderHairline : "#0fffffff"))
                            scale: ldArea.pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                            Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                            PointerGlow {
                                theme: root.theme; enabledGlow: !ldItemCard.act; cornerRadius: 10; glowRadius: 72; maxOpacity: 0.24
                                activeOverride: ldArea.containsMouse; manualX: ldArea.containsMouse ? ldArea.mouseX : -1; manualY: ldArea.containsMouse ? ldArea.mouseY : -1
                            }
                            ColumnLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; anchors.topMargin: 9; anchors.bottomMargin: 9; spacing: 2
                                Text { Layout.fillWidth: true; text: modelData.name; color: (ldItemCard.act || ldArea.containsMouse) ? "#f4f6f9" : "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Text { Layout.fillWidth: true; text: modelData.desc; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; elide: Text.ElideRight }
                            }
                            MouseArea { id: ldArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedLoader = modelData.id }
                        }
                    }
                }
            }

            // Selector desplegable completo de versiones (Releases / Snapshots / Todas + GlassSelect)
            ColumnLayout {
                visible: root.selectedLoader !== "horizon"
                Layout.fillWidth: true; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: (root.theme ? root.theme.tr("mc_ver_prefix") : "Versión de Minecraft") + " (" + root.filteredVersions.length + " disponibles)"
                        color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Medium
                    }
                    Row {
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "releases",  label: "Releases" },
                                { id: "snapshots", label: "Snapshots" },
                                { id: "all",       label: "Todas" }
                            ]
                            delegate: PillFilter {
                                required property var modelData
                                theme: root.theme; label: modelData.label; filledAccent: true; pillHeight: 24
                                active: root.versionFilter === modelData.id
                                onClicked: {
                                    root.versionFilter = modelData.id
                                    if (root.filteredVersions.length > 0) root.selectedVersion = root.filteredVersions[0].value
                                }
                            }
                        }
                    }
                }

                GlassSelect {
                    Layout.fillWidth: true
                    theme: root.theme
                    controlHeight: 38
                    currentValue: root.selectedVersion
                    options: root.filteredVersions
                    onValueSelected: function(v) { root.selectedVersion = v }
                }
            }

            // Memoria RAM Asignada (cuadro de texto exacto MB)
            ColumnLayout {
                visible: root.selectedLoader !== "horizon"
                Layout.fillWidth: true; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Row {
                        spacing: 6; Layout.fillWidth: true
                        Icon { width: 13; height: 13; name: "cpu"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: root.theme ? root.theme.tr("ram_assigned_caps") : "Memoria RAM Asignada (MB)"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Text {
                        text: (root.ramMb / 1024).toFixed(1) + " GB"
                        color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 12; font.weight: Font.Bold
                    }
                }
                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 36
                    monospace: true
                    placeholderText: "4096"
                    text: "" + root.ramMb
                    onEdited: function(v) {
                        var n = parseInt(v.replace(/[^0-9]/g, ""), 10)
                        if (!isNaN(n) && n >= 512) root.ramMb = Math.min(65536, n)
                    }
                }
            }

            // Opciones Avanzadas acordeón (al expandirse se desplaza suavemente dentro del Flickable!)
            AccordionSection {
                visible: root.selectedLoader !== "horizon"
                theme: root.theme
                title: "Opciones Avanzadas (Flags JVM y Hook)"
                expanded: false
                Text { text: "Argumentos JVM"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; text: root.jvmArgs; onEdited: function(v) { root.jvmArgs = v } }
                Text { text: "Comando Pre-Lanzamiento (opcional)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; placeholderText: "ej. gamemoderun"; text: root.preLaunch; onEdited: function(v) { root.preLaunch = v } }
            }

            // Horizon Rust note if selected
            RowLayout {
                visible: root.selectedLoader === "horizon"
                Layout.fillWidth: true; spacing: 10
                Text { Layout.fillWidth: true; text: "Instancia nativa Horizon Rust sin necesidad de JVM."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12 }
                GhostButton {
                    theme: root.theme; buttonHeight: 32; iconName: "download"
                    text: (root.controller && root.controller.is_preparing_horizon) ? "Preparando..." : "Preparar Runtime"
                    onClicked: if (root.controller) root.controller.prepare_horizon_runtime(true, false)
                }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // Footer fijo siempre visible fuera del área scrollable
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        GhostButton { theme: root.theme; buttonHeight: 38; text: root.theme ? root.theme.tr("cancel") : "Cancelar"; onClicked: root.isOpen = false }
        GhostButton {
            theme: root.theme; variant: "primary"; buttonHeight: 38; iconName: "plus"; horizontalPadding: 18
            text: root.theme ? root.theme.tr("create_inst_btn") : "Crear Instancia"
            onClicked: {
                if (!root.controller) return
                var nm = root.instName.trim()
                if (nm.length === 0) nm = (root.selectedLoader === "horizon" ? "Horizon Rust" : ("Minecraft " + root.selectedVersion))
                root.controller.create_instance_full(nm, root.selectedLoader === "horizon" ? "horizon" : root.selectedVersion, root.selectedLoader, "minecraft", Math.max(512, root.ramMb), root.jvmArgs, root.preLaunch)
                root.instName = ""
                root.isOpen = false
            }
        }
    }
}
