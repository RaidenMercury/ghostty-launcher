import QtQuick

QtObject {
    id: root

    property string preset: "obsidian"
    property string accentColor: "#10b981"
    property string uiFont: "minecraft"
    property string customFontFamily: ""
    property string backdropMode: "tagged"
    property string motionMode: "full"
    property bool ambientArtworkEnabled: true
    property bool particlesEnabled: true
    property bool particlesIdleEnabled: true
    property string particlePack: "cherry"
    property string particleDensity: "normal"
    property bool launchBurstEnabled: true
    property real uiScale: 1.0
    property string language: "es"

    property FontLoader mcFontRegular: FontLoader {
        source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Minecraft.otf"
    }
    property FontLoader mcFontBold: FontLoader {
        source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Minecraft-Bold.otf"
    }

    readonly property var presets: ({
        "obsidian": {
            id: "obsidian",
            label: "Obsidian Dark",
            bgVoid: "#0c0e12",
            bgSurface: "#14171e",
            bgElevated: "#1b1f28",
            bgCard: "#161a22",
            accent: "#10b981",
            accentHover: "#34d399"
        },
        "cobalt": {
            id: "cobalt",
            label: "Cobalt Slate",
            bgVoid: "#090d16",
            bgSurface: "#101726",
            bgElevated: "#172033",
            bgCard: "#131b2c",
            accent: "#3b82f6",
            accentHover: "#60a5fa"
        },
        "ember": {
            id: "ember",
            label: "Ember Carbon",
            bgVoid: "#110d0b",
            bgSurface: "#1b1411",
            bgElevated: "#251c17",
            bgCard: "#1f1713",
            accent: "#f59e0b",
            accentHover: "#fbbf24"
        },
        "crimson": {
            id: "crimson",
            label: "Crimson Forge",
            bgVoid: "#120a0c",
            bgSurface: "#1c1013",
            bgElevated: "#27161b",
            bgCard: "#211217",
            accent: "#ef4444",
            accentHover: "#f87171"
        },
        "teal": {
            id: "teal",
            label: "Nordic Teal",
            bgVoid: "#091112",
            bgSurface: "#101c1e",
            bgElevated: "#162629",
            bgCard: "#122023",
            accent: "#14b8a6",
            accentHover: "#2dd4bf"
        }
    })

    readonly property var accentSwatches: [
        { id: "emerald", label: "Esmeralda", hex: "#10b981" },
        { id: "cobalt", label: "Cobalto", hex: "#3b82f6" },
        { id: "amber", label: "Ámbar", hex: "#f59e0b" },
        { id: "crimson", label: "Carmesí", hex: "#ef4444" },
        { id: "teal", label: "Turquesa", hex: "#14b8a6" },
        { id: "rose", label: "Rosa Coral", hex: "#ec4899" }
    ]

    readonly property var currentPreset: presets[preset] ? presets[preset] : presets["obsidian"]
    readonly property color bgVoid: currentPreset.bgVoid
    readonly property color bgSurface: currentPreset.bgSurface
    readonly property color bgElevated: currentPreset.bgElevated
    readonly property color bgCard: currentPreset.bgCard
    readonly property color accent: accentColor.length === 7 ? accentColor : currentPreset.accent
    readonly property color accentHover: currentPreset.accentHover

    readonly property color textPrimary: "#f3f4f6"
    readonly property color textSecondary: "#d1d5db"
    readonly property color textMuted: "#9ca3af"
    readonly property color borderSubtle: "#1affffff"
    readonly property color borderStrong: "#29ffffff"
    readonly property color controlBg: "#0bffffff"
    readonly property color controlBgHover: "#14ffffff"
    readonly property color spectralMint: "#10b981"
    readonly property color spectralAmber: "#f59e0b"
    readonly property color spectralRose: "#ef4444"

    readonly property string displayFont: {
        if (uiFont === "minecraft" || uiFont === "pixel") {
            return mcFontRegular.name ? mcFontRegular.name : "Sans Serif"
        }
        if (uiFont === "mono") return "Monospace"
        if (uiFont === "custom" && customFontFamily.length > 0) return customFontFamily
        return "Sans Serif"
    }
    readonly property string bodyFont: {
        if (uiFont === "minecraft") {
            return mcFontRegular.name ? mcFontRegular.name : "Sans Serif"
        }
        if (uiFont === "mono") return "Monospace"
        if (uiFont === "custom" && customFontFamily.length > 0) return customFontFamily
        return "Sans Serif"
    }
    readonly property string monoFont: "Monospace"

    readonly property int durationFast: motionMode === "reduced" ? 40 : 140
    readonly property int durationNormal: motionMode === "reduced" ? 60 : 220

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
        var next = keys[(idx + 1) % keys.length]
        applyPreset(next)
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
            if (obj.uiScale !== undefined) uiScale = obj.uiScale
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
