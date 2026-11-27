import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import "../atoms"

ColumnLayout {
    id: root
    property var theme
    property var controller

    signal themeMutated()
    spacing: 18

    ColorDialog {
        id: accentPickerDialog
        title: root.theme ? root.theme.tr("accent_color_title") : "Color de Acento"
        selectedColor: root.theme ? root.theme.accent : "#10b981"
        onAccepted: {
            if (root.theme) {
                var c = selectedColor.toString()
                if (c.length >= 7) {
                    root.theme.accentColor = "#" + c.substring(c.length - 6)
                    root.themeMutated()
                }
            }
        }
    }

    // IDIOMA DEL LAUNCHER
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: root.theme ? root.theme.tr("lang_section_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { text: root.theme ? root.theme.tr("lang_section_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        Row {
            spacing: 10
            GhostButton {
                theme: root.theme; buttonHeight: 36; horizontalPadding: 18
                variant: (root.theme && root.theme.language === "es") ? "accent_subtle" : "ghost"
                text: root.theme ? root.theme.tr("lang_es") : ""; iconName: (root.theme && root.theme.language === "es") ? "check" : ""
                onClicked: if (root.theme) { root.theme.language = "es"; root.themeMutated() }
            }
            GhostButton {
                theme: root.theme; buttonHeight: 36; horizontalPadding: 18
                variant: (root.theme && root.theme.language === "en") ? "accent_subtle" : "ghost"
                text: root.theme ? root.theme.tr("lang_en") : ""; iconName: (root.theme && root.theme.language === "en") ? "check" : ""
                onClicked: if (root.theme) { root.theme.language = "en"; root.themeMutated() }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // ESCALA DE LA INTERFAZ
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: root.theme ? root.theme.tr("ui_scale_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("ui_scale_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        RowLayout {
            Layout.fillWidth: true; Layout.topMargin: 4; spacing: 10
            Repeater {
                model: [
                    { v: 0.90, titleKey: "scale_compact",     pct: "90%" },
                    { v: 1.00, titleKey: "scale_standard",    pct: "100%" },
                    { v: 1.08, titleKey: "scale_comfortable", pct: "108%" },
                    { v: 1.15, titleKey: "scale_wide",        pct: "115%" }
                ]
                delegate: Rectangle {
                    id: scaleCard
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 64; radius: 11
                    readonly property bool active: root.theme && Math.abs(root.theme.uiScale - modelData.v) < 0.02
                    color: active ? (root.theme ? root.theme.accentSoft : "#2210b981") : (scArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                    border.width: active ? 1.5 : 1
                    border.color: active ? (root.theme ? root.theme.accent : "#10b981") : (scArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.40) : "#44ffffff") : (root.theme ? root.theme.borderHairline : "#0fffffff"))
                    scale: scArea.pressed ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                    PointerGlow {
                        theme: root.theme; enabledGlow: !scaleCard.active; cornerRadius: 11; glowRadius: 72; maxOpacity: 0.22
                        activeOverride: scArea.containsMouse; manualX: scArea.containsMouse ? scArea.mouseX : -1; manualY: scArea.containsMouse ? scArea.mouseY : -1
                    }
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 11; spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr(modelData.titleKey) : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { visible: scaleCard.active; text: "✓"; color: root.theme ? root.theme.accent : "#10b981"; font.pixelSize: 12; font.bold: true }
                        }
                        Text { text: modelData.pct; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11 }
                    }
                    MouseArea { id: scArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.theme) { root.theme.uiScale = modelData.v; root.themeMutated() } }
                }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // TIPOGRAFÍA DEL LAUNCHER (Lista desplegable buscable: embebidas + todas las fuentes del sistema)
    readonly property var fontDropdownOptions: {
        var builtinBadge = root.theme ? root.theme.tr("font_badge_builtin") : ""
        var sysBadge = root.theme ? root.theme.tr("font_badge_system") : ""
        var opts = [
            { value: "__builtin__:sans",       label: root.theme ? root.theme.tr("font_card_sans_title") : "", badge: builtinBadge, previewFont: root.theme ? root.theme.interFamily : "" },
            { value: "__builtin__:minecraft",  label: root.theme ? root.theme.tr("font_card_mc_title") : "",   badge: builtinBadge, previewFont: root.theme ? root.theme.mcFamily : "" },
            { value: "__builtin__:silkscreen", label: root.theme ? root.theme.tr("font_card_silk_title") : "", badge: builtinBadge, previewFont: root.theme ? root.theme.silkFamily : "" },
            { value: "__builtin__:mono",       label: root.theme ? root.theme.tr("font_mono") : "",            badge: builtinBadge, previewFont: root.theme ? root.theme.monoFamily : "" },
            { value: "__builtin__:system",     label: root.theme ? root.theme.tr("font_card_sys_title") : "",  badge: sysBadge,     previewFont: "" }
        ]
        var sys = Qt.fontFamilies()
        for (var i = 0; i < sys.length; i++) {
            var fam = sys[i]
            if (!fam || fam.indexOf("Minecraft") === 0 || fam === "Silkscreen" || fam === "Inter" || fam === "JetBrains Mono") continue
            opts.push({ value: "sys:" + fam, label: fam, badge: sysBadge, previewFont: fam })
        }
        return opts
    }

    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("typography_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
            Text { text: root.theme ? root.theme.trFmt("font_count_fmt", root.fontDropdownOptions.length) : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10 }
        }
        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("typography_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        GlassSelect {
            Layout.fillWidth: true
            theme: root.theme
            controlHeight: 38
            searchable: true
            options: root.fontDropdownOptions
            currentValue: {
                if (!root.theme) return "__builtin__:sans"
                if (root.theme.uiFont === "custom" && root.theme.customFontFamily.length > 0) return "sys:" + root.theme.customFontFamily
                return "__builtin__:" + root.theme.uiFont
            }
            onValueSelected: function(v) {
                if (!root.theme) return
                if (v.indexOf("__builtin__:") === 0) {
                    root.theme.uiFont = v.substring(12)
                    root.theme.customFontFamily = ""
                } else if (v.indexOf("sys:") === 0) {
                    root.theme.uiFont = "custom"
                    root.theme.customFontFamily = v.substring(4)
                }
                root.themeMutated()
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // TEMA BASE + ACENTO + COLOR PICKER
    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        Text { text: root.theme ? root.theme.tr("theme_base_title") : "Tema Base y Acento"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: ["obsidian", "cobalt", "indigo", "ember", "crimson", "teal"]
                delegate: Rectangle {
                    required property string modelData
                    readonly property var p: root.theme ? root.theme.presets[modelData] : null
                    readonly property bool active: root.theme && root.theme.preset === modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 62; radius: 10
                    color: active ? (root.theme ? root.theme.accentSoft : "#2210b981") : (presetArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                    border.width: active ? 1.5 : 1; border.color: active ? (root.theme ? root.theme.accent : "#10b981") : (presetArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.35) : "#22ffffff") : "#12ffffff")
                    PointerGlow { theme: root.theme; cornerRadius: 10; glowRadius: 68; maxOpacity: 0.20; customColor: p ? p.accent : "#10b981"; activeOverride: presetArea.containsMouse; manualX: presetArea.containsMouse ? presetArea.mouseX : -1; manualY: presetArea.containsMouse ? presetArea.mouseY : -1 }
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 8; spacing: 5
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 5; color: p ? p.bgVoid : "#0c0e12"; border.width: 2; border.color: p ? p.accent : "#10b981" }
                        Text { Layout.fillWidth: true; text: p ? p.label : modelData; color: "#e2e7ef"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    }
                    MouseArea { id: presetArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.theme) { root.theme.applyPreset(modelData); root.themeMutated() } }
                }
            }
        }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: root.theme ? root.theme.accentSwatches : []
                delegate: Rectangle {
                    id: swBtn
                    required property var modelData
                    readonly property bool active: root.theme && root.theme.accentColor.toLowerCase() === modelData.hex.toLowerCase()
                    height: 30
                    width: swRow.implicitWidth + 20
                    radius: 8
                    color: active ? (root.theme ? root.theme.accentSoft : "#2210b981") : (swArea.containsMouse ? "#14ffffff" : "#0affffff")
                    border.width: 1
                    border.color: active ? modelData.hex : (swArea.containsMouse ? root.theme.rgba(modelData.hex, 0.55) : "#14ffffff")
                    scale: swArea.pressed ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                    PointerGlow { theme: root.theme; cornerRadius: 8; glowRadius: 56; maxOpacity: 0.24; customColor: modelData.hex; activeOverride: swArea.containsMouse; manualX: swArea.containsMouse ? swArea.mouseX : -1; manualY: swArea.containsMouse ? swArea.mouseY : -1 }
                    Row {
                        id: swRow; anchors.centerIn: parent; spacing: 7
                        Rectangle { width: 12; height: 12; radius: 3; color: modelData.hex; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: root.theme ? root.theme.tr(modelData.key) : modelData.id; color: active ? "#f4f6f9" : "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: swArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.theme) { root.theme.accentColor = modelData.hex; root.themeMutated() } }
                }
            }

            // Selector de Color personalizado (Color Picker + Código Hex editable)
            Rectangle {
                height: 30
                width: pickerRow.implicitWidth + 16
                radius: 8
                color: pickerArea.containsMouse ? "#14ffffff" : "#0affffff"
                border.width: 1
                border.color: pickerArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#44ffffff") : "#14ffffff"
                PointerGlow { theme: root.theme; cornerRadius: 8; glowRadius: 62; maxOpacity: 0.22; activeOverride: pickerArea.containsMouse; manualX: pickerArea.containsMouse ? pickerArea.mouseX : -1; manualY: pickerArea.containsMouse ? pickerArea.mouseY : -1 }
                Row {
                    id: pickerRow; anchors.centerIn: parent; spacing: 8
                    Rectangle {
                        width: 16; height: 16; radius: 4
                        color: root.theme ? root.theme.accent : "#10b981"
                        border.width: 1; border.color: "#55ffffff"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.theme ? root.theme.accentColor.toUpperCase() : "#10B981"
                        color: "#f4f6f9"
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.pixelSize: 11; font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.theme ? root.theme.tr("color_selector") : ""
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: pickerArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: accentPickerDialog.open()
                }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // PARTÍCULAS Y EFECTOS DE MOVIMIENTO (Reorganizado en 2 columnas espaciadas con switches + densidad)
    ColumnLayout {
        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 12
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.theme ? root.theme.tr("particles_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("particles_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
            }
            GhostButton {
                theme: root.theme; buttonHeight: 32; iconName: "play"; iconFilled: true; text: root.theme ? root.theme.tr("test_wave") : ""
                onClicked: if (root.controller) root.controller.trigger_burst("preview")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // Columna Izquierda: Switches estructurados de comportamiento
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: Math.max(fxCol.implicitHeight, packCol.implicitHeight) + 28
                radius: 12
                color: root.theme ? root.theme.bgCard : "#171b23"
                border.width: 1
                border.color: root.theme ? root.theme.borderHairline : "#12ffffff"

                ColumnLayout {
                    id: fxCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 14
                    spacing: 11

                    Text {
                        text: root.theme ? root.theme.tr("particles_behavior_caps") : ""
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10; font.weight: Font.Bold
                    }

                    Repeater {
                        model: [
                            { titleKey: "particle_toggle_main",  subKey: "particle_toggle_main_sub",  flag: "enabled" },
                            { titleKey: "particle_toggle_idle",  subKey: "particle_toggle_idle_sub",  flag: "idle" },
                            { titleKey: "particle_toggle_burst", subKey: "particle_toggle_burst_sub", flag: "burst" }
                        ]
                        delegate: RowLayout {
                            id: ptRow
                            required property var modelData
                            readonly property bool checked: !root.theme ? false : (modelData.flag === "enabled" ? root.theme.particlesEnabled : (modelData.flag === "idle" ? root.theme.particlesIdleEnabled : root.theme.launchBurstEnabled))
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.theme ? root.theme.tr(ptRow.modelData.titleKey) : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.DemiBold }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.theme ? root.theme.tr(ptRow.modelData.subKey) : ""; color: "#6b7280"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10 }
                            }

                            Rectangle {
                                Layout.preferredWidth: 34; Layout.preferredHeight: 19; radius: 9.5
                                color: ptRow.checked ? (root.theme ? root.theme.accent : "#10b981") : "#44000000"
                                border.width: 1; border.color: ptRow.checked ? "transparent" : "#29ffffff"
                                Behavior on color { ColorAnimation { duration: 130 } }
                                Rectangle {
                                    width: 13; height: 13; radius: 6.5; y: 2; x: ptRow.checked ? 18 : 2; color: "#ffffff"
                                    Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!root.theme) return
                                        if (ptRow.modelData.flag === "enabled") root.theme.particlesEnabled = !root.theme.particlesEnabled
                                        else if (ptRow.modelData.flag === "idle") root.theme.particlesIdleEnabled = !root.theme.particlesIdleEnabled
                                        else root.theme.launchBurstEnabled = !root.theme.launchBurstEnabled
                                        root.themeMutated()
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#12ffffff" }

                    Text {
                        text: root.theme ? root.theme.tr("particles_fx_flags") : ""
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10; font.weight: Font.Bold
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        PillFilter { fillWidth: true; theme: root.theme; label: root.theme ? root.theme.tr("backdrop_blur_chip") : ""; active: root.theme && root.theme.backdropMode !== "translucent"; onClicked: if (root.theme) { root.theme.backdropMode = (root.theme.backdropMode === "translucent" ? "auto" : "translucent"); root.themeMutated() } }
                        PillFilter { fillWidth: true; theme: root.theme; label: root.theme ? root.theme.tr("motion_fluid_chip") : ""; active: root.theme && !root.theme.isReducedMotion; onClicked: if (root.theme) { root.theme.motionMode = (root.theme.isReducedMotion ? "fluid" : "minimal"); root.themeMutated() } }
                    }
                }
            }

            // Columna Derecha: Pack visual de partículas + Control segmentado de Densidad
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: Math.max(fxCol.implicitHeight, packCol.implicitHeight) + 28
                radius: 12
                color: root.theme ? root.theme.bgCard : "#171b23"
                border.width: 1
                border.color: root.theme ? root.theme.borderHairline : "#12ffffff"

                ColumnLayout {
                    id: packCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 14
                    spacing: 10

                    Text {
                        text: root.theme ? root.theme.tr("particles_pack_caps") : ""
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10; font.weight: Font.Bold
                    }

                    Flow {
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: [
                                { id: "cherry",  key: "pack_cherry" },
                                { id: "crit",    key: "pack_crit" },
                                { id: "potion",  key: "pack_potion" },
                                { id: "enchant", key: "pack_enchant" },
                                { id: "items",   key: "pack_items" },
                                { id: "all",     key: "pack_all" }
                            ]
                            delegate: PillFilter {
                                required property var modelData
                                theme: root.theme; label: root.theme ? root.theme.tr(modelData.key) : ""
                                active: root.theme && root.theme.particlePack === modelData.id
                                onClicked: if (root.theme) { root.theme.particlePack = modelData.id; root.themeMutated() }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#12ffffff" }

                    Text {
                        text: root.theme ? root.theme.tr("density_label") : ""
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 10; font.weight: Font.Bold
                    }

                    SegmentedControl {
                        Layout.fillWidth: true
                        theme: root.theme
                        controlHeight: 32
                        fillWidth: true
                        currentValue: root.theme ? root.theme.particleDensity : "vivid"
                        options: [
                            { id: "subtle", label: root.theme ? root.theme.tr("density_subtle") : "" },
                            { id: "normal", label: root.theme ? root.theme.tr("density_normal") : "" },
                            { id: "vivid",  label: root.theme ? root.theme.tr("density_vivid") : "" }
                        ]
                        onSelected: function(v) { if (root.theme) { root.theme.particleDensity = v; root.themeMutated() } }
                    }
                }
            }
        }
    }
}
