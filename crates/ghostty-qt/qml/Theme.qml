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
            return mcFontRegular.status === FontLoader.Ready ? mcFontRegular.name : "Sans Serif"
        }
        if (uiFont === "mono") return "JetBrains Mono, Liberation Mono, Monospace"
        if (uiFont === "custom" && customFontFamily.length > 0) return customFontFamily
        return "Inter, Noto Sans, Liberation Sans, Sans Serif"
    }
    readonly property string bodyFont: {
        if (uiFont === "minecraft") {
            return mcFontRegular.status === FontLoader.Ready ? mcFontRegular.name : "Sans Serif"
        }
        if (uiFont === "mono") return "JetBrains Mono, Liberation Mono, Monospace"
        if (uiFont === "custom" && customFontFamily.length > 0) return customFontFamily
        return "Inter, Noto Sans, Liberation Sans, Sans Serif"
    }
    readonly property string monoFont: {
        if (uiFont === "minecraft") {
            return mcFontRegular.status === FontLoader.Ready ? mcFontRegular.name : "Monospace"
        }
        return "JetBrains Mono, Liberation Mono, DejaVu Sans Mono, Monospace"
    }

    function tr(key) {
        var es = {
            nav_instances: "Estancias",
            nav_discover: "Explorar",
            nav_mods: "Contenido",
            nav_settings: "Ajustes",
            new_instance: "Nueva Estancia",
            search_instances: "Buscar estancia...",
            all: "Todos",
            favorites: "Favoritos",
            modpacks: "Modpacks",
            vanilla: "Vanilla",
            group: "Grupo",
            hours_played: " h jugadas",
            session_running: "Sesión en ejecución",
            ready_to_play: "Listo para jugar",
            stop_game: "DETENER",
            starting_game: "INICIANDO...",
            play_now: "JUGAR AHORA",
            mods_manager: "Gestor de Mods",
            instance_settings: "Ajustes de Estancia",
            open_folder: "Abrir Carpeta",
            console: "Consola",
            export_label: "Exportar",
            delete_label: "Eliminar",
            mem_java_title: "Asignación de Memoria y Java",
            mem_java_sub: "Parámetros de la máquina virtual activos para esta estancia",
            java_exec: "EJECUTABLE JAVA",
            jvm_args: "ARGUMENTOS JVM",
            resolution: "RESOLUCIÓN",
            hooks_env_title: "Hooks de Ejecución y Entorno",
            hooks_env_sub: "Comandos previos al inicio y posteriores al cierre",
            settings_title: "CONFIGURACIÓN GLOBAL Y DE ESTANCIA",
            settings_synced: "Sincronizado con estancia activa: ",
            settings_global_sub: "Ajustes de apariencia, Java, memoria RAM y Discord RPC",
            root_folder: "Carpeta Raíz",
            save_changes: "Guardar Cambios",
            sec_general: "General",
            sec_java: "Java y Ruta",
            sec_memory: "Memoria RAM",
            sec_discord: "Discord RPC",
            sec_appearance: "Apariencia",
            sec_advanced: "Avanzado",
            theme_base_title: "Tema Base del Launcher",
            theme_base_sub: "Selecciona la atmósfera cromática principal de las superficies y paneles.",
            accent_color_title: "Color de Acento",
            typography_title: "Tipografía de la Interfaz",
            particles_title: "Partículas Oficiales de Minecraft",
            particles_sub: "Sprites pixel-art originales que emergen desde el borde inferior en reposo y al iniciar.",
            test_wave: "Probar ola",
            disc_featured: "DESTACADOS EN",
            disc_search_ph: "Buscar en ",
            disc_install: "Instalar",
            disc_versions: "Versiones",
            create_title: "CREAR NUEVA ESTANCIA",
            create_sub: "Configura el motor, versión de Minecraft y memoria RAM dedicada",
            create_btn: "+ Crear Instancia",
            cancel: "Cancelar",
            drag_to_reorder: "Arrastra para reordenar"
        }
        var en = {
            nav_instances: "Instances",
            nav_discover: "Discover",
            nav_mods: "Content",
            nav_settings: "Settings",
            new_instance: "New Instance",
            search_instances: "Search instances...",
            all: "All",
            favorites: "Favorites",
            modpacks: "Modpacks",
            vanilla: "Vanilla",
            group: "Group",
            hours_played: " h played",
            session_running: "Session running",
            ready_to_play: "Ready to play",
            stop_game: "STOP",
            starting_game: "STARTING...",
            play_now: "PLAY NOW",
            mods_manager: "Mods Manager",
            instance_settings: "Instance Settings",
            open_folder: "Open Folder",
            console: "Console",
            export_label: "Export",
            delete_label: "Delete",
            mem_java_title: "Memory & Java Allocation",
            mem_java_sub: "Active virtual machine parameters for this instance",
            java_exec: "JAVA EXECUTABLE",
            jvm_args: "JVM ARGUMENTS",
            resolution: "RESOLUTION",
            hooks_env_title: "Execution Hooks & Environment",
            hooks_env_sub: "Pre-launch and post-exit commands",
            settings_title: "GLOBAL & INSTANCE SETTINGS",
            settings_synced: "Synced with active instance: ",
            settings_global_sub: "Appearance, Java runtime, RAM memory and Discord RPC",
            root_folder: "Root Folder",
            save_changes: "Save Changes",
            sec_general: "General",
            sec_java: "Java & Path",
            sec_memory: "RAM Memory",
            sec_discord: "Discord RPC",
            sec_appearance: "Appearance",
            sec_advanced: "Advanced",
            theme_base_title: "Launcher Base Theme",
            theme_base_sub: "Choose the main color atmosphere for surfaces and panels.",
            accent_color_title: "Accent Color",
            typography_title: "Interface Typography",
            particles_title: "Official Minecraft Particles",
            particles_sub: "Original pixel-art sprites rising from the bottom edge on idle and launch.",
            test_wave: "Test Wave",
            disc_featured: "FEATURED IN",
            disc_search_ph: "Search in ",
            disc_install: "Install",
            disc_versions: "Versions",
            create_title: "CREATE NEW INSTANCE",
            create_sub: "Configure loader engine, Minecraft version and dedicated RAM",
            create_btn: "+ Create Instance",
            cancel: "Cancel",
            drag_to_reorder: "Drag to reorder"
        }
        var dict = language === "en" ? en : es
        return dict[key] !== undefined ? dict[key] : key
    }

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
