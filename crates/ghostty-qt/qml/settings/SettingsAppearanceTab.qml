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
        Text { text: "IDIOMA DEL LAUNCHER"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { text: "Elige el idioma de la interfaz de usuario."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
        Row {
            spacing: 10
            GhostButton {
                theme: root.theme; buttonHeight: 36; horizontalPadding: 18
                variant: (root.theme && root.theme.language === "es") ? "primary" : "ghost"
                text: "Español"; iconName: (root.theme && root.theme.language === "es") ? "check" : ""
                onClicked: if (root.theme) { root.theme.language = "es"; root.themeMutated() }
            }
            GhostButton {
                theme: root.theme; buttonHeight: 36; horizontalPadding: 18
                variant: (root.theme && root.theme.language === "en") ? "primary" : "ghost"
                text: "English"; iconName: (root.theme && root.theme.language === "en") ? "check" : ""
                onClicked: if (root.theme) { root.theme.language = "en"; root.themeMutated() }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

    // ESCALA DE LA INTERFAZ (4 cards exactas a 04_wk_settings_appearance.png)
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: "ESCALA DE LA INTERFAZ"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Reescala dinámicamente toda la interfaz para pantallas de menor resolución (720p, Steam Deck) o monitores grandes sin romper el diseño."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        RowLayout {
            Layout.fillWidth: true; Layout.topMargin: 4; spacing: 10
            Repeater {
                model: [
                    { v: 0.90, title: "Compacta", pct: "90%" },
                    { v: 1.00, title: "Estándar", pct: "100%" },
                    { v: 1.08, title: "Cómoda",   pct: "108%" },
                    { v: 1.15, title: "Amplia",   pct: "115%" }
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
                            Text { Layout.fillWidth: true; text: modelData.title; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold }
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

    // TIPOGRAFÍA DEL LAUNCHER
    ColumnLayout {
        Layout.fillWidth: true; spacing: 8
        Text { text: "Tipografía del Launcher"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Elige entre lectura densa estilo workbench, estética Minecraft pixelada (OFL) o una fuente instalada en tu sistema."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        GridLayout {
            Layout.fillWidth: true; columns: 2; columnSpacing: 10; rowSpacing: 10
            Repeater {
                model: [
                    { id: "sans",       title: "Inter Workbench (Por defecto)", desc: "Legibilidad precisa y densa para gestión de mods e instancias" },
                    { id: "minecraft",  title: "Minecraft Original (OFL)",      desc: "Fuente fiel pixel-por-pixel al estilo clásico de Minecraft Java" },
                    { id: "silkscreen", title: "Arcade Crisp (Silkscreen OFL)", desc: "Bloque pixel clásico de alta nitidez para estética retro" },
                    { id: "system",     title: "Sistema operativo",             desc: "Fuente nativa del escritorio actual" },
                    { id: "custom",     title: "Personalizada",                 desc: "Cualquier familia instalada en tu sistema" }
                ]
                delegate: Rectangle {
                    id: fontCard
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.preferredHeight: 74; radius: 11
                    readonly property bool active: root.theme && root.theme.uiFont === modelData.id
                    color: active ? (root.theme ? root.theme.accentSoft : "#2210b981") : (fArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                    border.width: active ? 1.5 : 1
                    border.color: active ? (root.theme ? root.theme.accent : "#10b981") : (fArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.40) : "#44ffffff") : (root.theme ? root.theme.borderHairline : "#0fffffff"))
                    scale: fArea.pressed ? 0.98 : 1.0
                    Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                    PointerGlow {
                        theme: root.theme; enabledGlow: !fontCard.active; cornerRadius: 11; glowRadius: 96; maxOpacity: 0.22
                        activeOverride: fArea.containsMouse; manualX: fArea.containsMouse ? fArea.mouseX : -1; manualY: fArea.containsMouse ? fArea.mouseY : -1
                    }
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 11; spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true; text: modelData.title; color: "#f4f6f9"
                                font.family: modelData.id === "minecraft" ? (root.theme ? root.theme.mcFamily : "Sans Serif")
                                    : (modelData.id === "silkscreen" ? (root.theme ? root.theme.silkFamily : "Sans Serif") : (root.theme ? root.theme.interFamily : "Sans Serif"))
                                font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight
                            }
                            Text { visible: fontCard.active; text: "✓"; color: root.theme ? root.theme.accent : "#10b981"; font.pixelSize: 12; font.bold: true }
                        }
                        Text { Layout.fillWidth: true; text: modelData.desc; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                    }
                    MouseArea { id: fArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.theme) { root.theme.uiFont = modelData.id; root.themeMutated() } }
                }
            }
        }

        RowLayout {
            visible: root.theme && root.theme.uiFont === "custom"
            Layout.fillWidth: true; spacing: 8
            GlassInput {
                Layout.fillWidth: true; theme: root.theme; boxHeight: 36; placeholderText: "Nombre exacto de fuente (ej. Inter, Roboto, Noto Sans)"
                text: root.theme ? root.theme.customFontFamily : ""
                onEdited: function(v) { if (root.theme) { root.theme.customFontFamily = v; root.themeMutated() } }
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
                        Text { text: root.theme ? root.theme.tr(modelData.key) : modelData.id; color: active ? "#f4f6f9" : "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: active ? Font.Bold : Font.Medium; anchors.verticalCenter: parent.verticalCenter }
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
                        text: "Selector"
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

    // PARTÍCULAS Y EFECTOS DE MOVIMIENTO
    ColumnLayout {
        Layout.fillWidth: true; spacing: 10
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true; spacing: 2
                Text { text: "Partículas Oficiales de Minecraft"; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                Text { text: "Sprites pixel-art originales, movimiento fluido y backdrop cristalino."; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
            }
            GhostButton {
                theme: root.theme; buttonHeight: 32; iconName: "play"; iconFilled: true; text: "Probar ola"
                onClicked: if (root.controller) root.controller.trigger_burst("preview")
            }
        }
        Flow {
            Layout.fillWidth: true; spacing: 8
            PillFilter { theme: root.theme; label: "Partículas: " + (root.theme && root.theme.particlesEnabled ? "ON" : "OFF"); active: root.theme && root.theme.particlesEnabled; onClicked: if (root.theme) { root.theme.particlesEnabled = !root.theme.particlesEnabled; root.themeMutated() } }
            PillFilter { theme: root.theme; label: "Flujo en reposo"; active: root.theme && root.theme.particlesIdleEnabled; onClicked: if (root.theme) { root.theme.particlesIdleEnabled = !root.theme.particlesIdleEnabled; root.themeMutated() } }
            PillFilter { theme: root.theme; label: "Blur cristalino"; active: root.theme && root.theme.backdropMode !== "translucent"; onClicked: if (root.theme) { root.theme.backdropMode = (root.theme.backdropMode === "translucent" ? "auto" : "translucent"); root.themeMutated() } }
            PillFilter { theme: root.theme; label: "Animación fluida"; active: root.theme && !root.theme.isReducedMotion; onClicked: if (root.theme) { root.theme.motionMode = (root.theme.isReducedMotion ? "fluid" : "minimal"); root.themeMutated() } }
        }
        Flow {
            Layout.fillWidth: true; spacing: 8
            Repeater {
                model: [
                    { id: "cherry", label: "Pétalos Cherry" },
                    { id: "crit",   label: "Críticos / Spells" },
                    { id: "potion", label: "Burbujas Poción" },
                    { id: "enchant",label: "Runas de Mesa" },
                    { id: "items",  label: "Corazones / Notas" },
                    { id: "all",    label: "Mezcla Completa" }
                ]
                delegate: PillFilter {
                    required property var modelData
                    theme: root.theme; label: modelData.label
                    active: root.theme && root.theme.particlePack === modelData.id
                    onClicked: if (root.theme) { root.theme.particlePack = modelData.id; root.themeMutated() }
                }
            }
        }
    }
}
