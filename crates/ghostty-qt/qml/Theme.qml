import QtQuick

QtObject {
    id: root

    property string preset: "obsidian"
    property string accentColor: "#10b981"
    property string uiFont: "sans"
    property string customFontFamily: ""
    property string backdropMode: "auto"
    property string motionMode: "fluid"
    property bool ambientArtworkEnabled: true
    property bool particlesEnabled: true
    property bool particlesIdleEnabled: true
    property string particlePack: "cherry"
    property string particleDensity: "vivid"
    property bool launchBurstEnabled: true
    property real uiScale: 1.0
    property string language: "es"

    // Motor de Movimiento Unificado (Emil Kowalski / Animate): curvas GPU, nunca ease-in ni scale(0)
    readonly property var easeOut: [0.23, 1.0, 0.32, 1.0]
    readonly property var easeInOut: [0.77, 0.0, 0.175, 1.0]
    readonly property var easeDrawer: [0.32, 0.72, 0.0, 1.0]
    readonly property var easeCurve: easeOut
    readonly property bool isReducedMotion: motionMode === "minimal" || motionMode === "reduced"
    readonly property int durPress: isReducedMotion ? 45 : 110
    readonly property int durFast: isReducedMotion ? 55 : 140
    readonly property int durBase: isReducedMotion ? 70 : 190
    readonly property int durSlow: isReducedMotion ? 80 : 230
    readonly property int durDrawer: isReducedMotion ? 80 : 240
    readonly property int durationFast: durFast
    readonly property int durationNormal: durBase
    readonly property real springStiff: isReducedMotion ? 12.0 : 5.4
    readonly property real springDamp: isReducedMotion ? 1.0 : 0.48
    readonly property real islandSpring: isReducedMotion ? 12.0 : 4.8
    readonly property real islandDamp: isReducedMotion ? 1.0 : 0.46
    readonly property var tnumFeatures: ({ "tnum": 1 })
    readonly property bool isBlurEnabled: backdropMode !== "translucent"

    // Fuentes oficiales embebidas (mismas familias que WebKit package.json)
    property FontLoader interReg: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Inter-Regular.otf" }
    property FontLoader interMed: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Inter-Medium.otf" }
    property FontLoader interSemi: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Inter-SemiBold.otf" }
    property FontLoader interBold: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Inter-Bold.otf" }
    property FontLoader interExtra: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Inter-ExtraBold.otf" }
    property FontLoader jbReg: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/JetBrainsMono-Regular.ttf" }
    property FontLoader jbMed: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/JetBrainsMono-Medium.ttf" }
    property FontLoader jbBold: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/JetBrainsMono-Bold.ttf" }
    property FontLoader silkReg: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Silkscreen-Regular.ttf" }
    property FontLoader silkBold: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Silkscreen-Bold.ttf" }
    property FontLoader mcFontRegular: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Minecraft.otf" }
    property FontLoader mcFontBold: FontLoader { source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Minecraft-Bold.otf" }

    property I18n i18n: I18n {}
    readonly property var installedFonts: Qt.fontFamilies()

    readonly property string interFamily: interReg.status === FontLoader.Ready ? interReg.name : "Sans Serif"
    readonly property string monoFamily: jbReg.status === FontLoader.Ready ? jbReg.name : "Monospace"
    readonly property string silkFamily: silkReg.status === FontLoader.Ready ? silkReg.name : mcFamily
    readonly property string mcFamily: mcFontRegular.status === FontLoader.Ready ? mcFontRegular.name : interFamily

    readonly property bool isCustomFontValid: {
        var q = (customFontFamily || "").trim().toLowerCase()
        if (q.length === 0 || !installedFonts) return false
        for (var i = 0; i < installedFonts.length; i++) {
            if (installedFonts[i].toLowerCase() === q) return true
        }
        return false
    }
    readonly property string resolvedCustomFont: {
        var q = (customFontFamily || "").trim().toLowerCase()
        if (q.length === 0 || !installedFonts) return interFamily
        for (var i = 0; i < installedFonts.length; i++) {
            if (installedFonts[i].toLowerCase() === q) return installedFonts[i]
        }
        return interFamily
    }

    // Colores exactos de src/utils/theme.ts (THEME_PRESETS)
    readonly property var presets: ({
        "obsidian": { id: "obsidian", label: "Obsidian Emerald", bgVoid: "#0c0e12", bgSurface: "#12151b", bgCard: "#171b23", bgElevated: "#1d222c", accent: "#10b981", accentHover: "#34d399" },
        "cobalt":   { id: "cobalt",   label: "Graphite Cobalt",  bgVoid: "#0b0f14", bgSurface: "#11161f", bgCard: "#161c28", bgElevated: "#1d2534", accent: "#3b82f6", accentHover: "#60a5fa" },
        "indigo":   { id: "indigo",   label: "Obsidian Indigo",  bgVoid: "#0c0d14", bgSurface: "#12131d", bgCard: "#171926", bgElevated: "#1e2133", accent: "#6366f1", accentHover: "#818cf8" },
        "ember":    { id: "ember",    label: "Charcoal Amber",   bgVoid: "#110f0d", bgSurface: "#171411", bgCard: "#1e1a16", bgElevated: "#26211c", accent: "#f59e0b", accentHover: "#fbbf24" },
        "crimson":  { id: "crimson",  label: "Smoked Crimson",   bgVoid: "#110d0f", bgSurface: "#181215", bgCard: "#1f171b", bgElevated: "#271e23", accent: "#ef4444", accentHover: "#f87171" },
        "teal":     { id: "teal",     label: "Abyssal Teal",     bgVoid: "#0a1011", bgSurface: "#0f1719", bgCard: "#141e21", bgElevated: "#1a272b", accent: "#14b8a6", accentHover: "#2dd4bf" }
    })

    readonly property var accentSwatches: [
        { id: "emerald", key: "swatch_emerald", hex: "#10b981" },
        { id: "cobalt",  key: "swatch_cobalt",  hex: "#3b82f6" },
        { id: "indigo",  key: "swatch_indigo",  hex: "#6366f1" },
        { id: "amber",   key: "swatch_amber",   hex: "#f59e0b" },
        { id: "crimson", key: "swatch_crimson", hex: "#ef4444" },
        { id: "teal",    key: "swatch_teal",    hex: "#14b8a6" },
        { id: "zinc",    key: "swatch_zinc",    hex: "#e4e4e7" }
    ]

    readonly property var currentPreset: presets[preset] ? presets[preset] : presets["obsidian"]
    readonly property color bgVoid: currentPreset.bgVoid
    readonly property color bgSurface: currentPreset.bgSurface
    readonly property color bgCard: currentPreset.bgCard
    readonly property color bgElevated: currentPreset.bgElevated
    readonly property color accent: accentColor.length === 7 ? accentColor : currentPreset.accent
    readonly property color accentHover: Qt.lighter(accent, 1.12)
    readonly property color accentFg: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.62 ? "#0b0e12" : "#ffffff"

    // Paleta hairline & glass exacta de src/index.css
    readonly property color textPrimary: "#f4f6f9"
    readonly property color textSecondary: "#e2e7ef"
    readonly property color textMuted: "#9ca3af"
    readonly property color textSubtle: "#6b7280"
    readonly property color borderHairline: "#0fffffff"
    readonly property color borderSubtle: "#14ffffff"
    readonly property color borderStrong: "#1fffffff"
    readonly property color controlBg: "#0affffff"
    readonly property color controlBgHover: "#17ffffff"
    readonly property color inputBg: "#b8090b0f"
    readonly property color glassCardBg: "#08ffffff"
    readonly property color accentSoft: rgba(accent, 0.14)
    readonly property color accentBorder: rgba(accent, 0.40)
    readonly property color accentGlow: rgba(accent, 0.22)
    readonly property color spectralMint: "#10b981"
    readonly property color spectralAmber: "#f59e0b"
    readonly property color spectralRose: "#ef4444"

    // Selección de fuente exacta a UI_FONT_OPTIONS
    readonly property string displayFont: {
        if (uiFont === "minecraft" || uiFont === "pixel") return mcFamily
        if (uiFont === "silkscreen") return silkFamily
        if (uiFont === "mono") return monoFamily
        if (uiFont === "system") return ""
        if (uiFont === "custom") return resolvedCustomFont
        return interFamily
    }
    readonly property string bodyFont: displayFont
    readonly property string monoFont: {
        if (uiFont === "minecraft") return mcFamily
        if (uiFont === "silkscreen") return silkFamily
        if (uiFont === "custom") return resolvedCustomFont
        return monoFamily
    }
    readonly property string pixelAccentFont: mcFamily

    function tr(key) {
        return i18n.tr(language, key)
    }

    function trFmt(key, arg1, arg2) {
        var a1 = (arg1 !== undefined && arg1 !== null) ? ("" + arg1) : ""
        var a2 = (arg2 !== undefined && arg2 !== null) ? ("" + arg2) : ""
        return tr(key).replace(/%([12])(?![0-9])/g, function(_, idx) {
            return idx === "1" ? a1 : a2
        })
    }

    function rgba(hexOrColor, alpha) {
        var c = Qt.color(hexOrColor)
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    function applyPreset(presetId) {
        if (presets[presetId]) {
            preset = presetId
            accentColor = presets[presetId].accent
        }
    }

    function cyclePreset() {
        var keys = ["obsidian", "cobalt", "ember", "crimson", "teal"]
        var idx = keys.indexOf(preset)
        applyPreset(keys[(idx + 1) % keys.length])
    }

    function loadFromJson(jsonStr) {
        if (!jsonStr || jsonStr.length < 2) return
        try {
            var obj = JSON.parse(jsonStr)
            if (obj.preset) preset = obj.preset
            if (obj.accentColor) accentColor = obj.accentColor
            if (obj.uiFont) uiFont = obj.uiFont
            if (obj.customFontFamily !== undefined) customFontFamily = obj.customFontFamily
            if (obj.backdropMode) backdropMode = obj.backdropMode
            if (obj.motionMode) motionMode = obj.motionMode
            if (obj.ambientArtworkEnabled !== undefined) ambientArtworkEnabled = obj.ambientArtworkEnabled
            if (obj.particlesEnabled !== undefined) particlesEnabled = obj.particlesEnabled
            if (obj.particlesIdleEnabled !== undefined) particlesIdleEnabled = obj.particlesIdleEnabled
            if (obj.particlePack) particlePack = obj.particlePack
            if (obj.particleDensity) particleDensity = obj.particleDensity
            if (obj.launchBurstEnabled !== undefined) launchBurstEnabled = obj.launchBurstEnabled
            if (obj.uiScale !== undefined) {
                var sc = Number(obj.uiScale)
                uiScale = (sc >= 0.85 && sc <= 1.25) ? sc : 1.0
            }
            if (obj.language) language = obj.language
        } catch (e) {}
    }

    function toJson() {
        return JSON.stringify({
            preset: preset,
            accentColor: accentColor,
            uiFont: uiFont,
            customFontFamily: customFontFamily,
            backdropMode: backdropMode,
            motionMode: motionMode,
            ambientArtworkEnabled: ambientArtworkEnabled,
            particlesEnabled: particlesEnabled,
            particlesIdleEnabled: particlesIdleEnabled,
            particlePack: particlePack,
            particleDensity: particleDensity,
            launchBurstEnabled: launchBurstEnabled,
            uiScale: uiScale,
            language: language
        })
    }
}
