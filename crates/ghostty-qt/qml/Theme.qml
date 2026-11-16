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

    // Motion & typography parity tokens (WORKBENCH_EASE = [0.16, 1, 0.3, 1])
    readonly property var easeCurve: [0.16, 1.0, 0.3, 1.0]
    readonly property int durFast: 120
    readonly property int durBase: 180
    readonly property int durSlow: 240
    readonly property var tnumFeatures: ({ "tnum": 1 })

    property FontLoader mcFontRegular: FontLoader {
        source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Minecraft.otf"
    }
    property FontLoader mcFontBold: FontLoader {
        source: "qrc:/qt/qml/com/ghostty/launcher/fonts/Minecraft-Bold.otf"
    }

    // Cache installed system font families once at startup (avoids O(n) scanning on bindings)
    readonly property var installedFonts: Qt.fontFamilies()

    function findInstalledFont(candidates, fallback) {
        var avail = installedFonts
        if (avail && avail.length > 0) {
            for (var c = 0; c < candidates.length; c++) {
                var target = candidates[c].toLowerCase()
                for (var i = 0; i < avail.length; i++) {
                    if (avail[i].toLowerCase() === target) {
                        return avail[i]
                    }
                }
            }
        }
        return fallback
    }

    readonly property string resolvedSansFont: findInstalledFont(
        ["Inter", "Noto Sans", "Liberation Sans", "DejaVu Sans", "Cantarell", "Ubuntu"],
        "Sans Serif"
    )
    readonly property string resolvedMonoFont: findInstalledFont(
        ["JetBrains Mono", "Fira Code", "Liberation Mono", "DejaVu Sans Mono", "Noto Sans Mono"],
        "Monospace"
    )
    readonly property bool isCustomFontValid: {
        var q = (customFontFamily || "").trim().toLowerCase()
        if (q.length === 0) return false
        var avail = installedFonts
        if (!avail) return false
        for (var i = 0; i < avail.length; i++) {
            if (avail[i].toLowerCase() === q) return true
        }
        return false
    }
    readonly property string resolvedCustomFont: {
        var q = (customFontFamily || "").trim().toLowerCase()
        if (q.length === 0) return resolvedSansFont
        var avail = installedFonts
        if (avail) {
            for (var i = 0; i < avail.length; i++) {
                if (avail[i].toLowerCase() === q) return avail[i]
            }
        }
        return resolvedSansFont
    }

    readonly property var presets: ({
        "obsidian": {
            id: "obsidian", label: "Obsidian Dark",
            bgVoid: "#0c0e12", bgSurface: "#14171e", bgElevated: "#1b1f28", bgCard: "#161a22",
            accent: "#10b981", accentHover: "#34d399"
        },
        "cobalt": {
            id: "cobalt", label: "Cobalt Slate",
            bgVoid: "#090d16", bgSurface: "#101726", bgElevated: "#172033", bgCard: "#131b2c",
            accent: "#3b82f6", accentHover: "#60a5fa"
        },
        "ember": {
            id: "ember", label: "Ember Carbon",
            bgVoid: "#110d0b", bgSurface: "#1b1411", bgElevated: "#251c17", bgCard: "#1f1713",
            accent: "#f59e0b", accentHover: "#fbbf24"
        },
        "crimson": {
            id: "crimson", label: "Crimson Forge",
            bgVoid: "#120a0c", bgSurface: "#1c1013", bgElevated: "#27161b", bgCard: "#211217",
            accent: "#ef4444", accentHover: "#f87171"
        },
        "teal": {
            id: "teal", label: "Nordic Teal",
            bgVoid: "#091112", bgSurface: "#101c1e", bgElevated: "#162629", bgCard: "#122023",
            accent: "#14b8a6", accentHover: "#2dd4bf"
        }
    })

    readonly property var accentSwatches: [
        { id: "emerald", key: "swatch_emerald", hex: "#10b981" },
        { id: "cobalt", key: "swatch_cobalt", hex: "#3b82f6" },
        { id: "amber", key: "swatch_amber", hex: "#f59e0b" },
        { id: "crimson", key: "swatch_crimson", hex: "#ef4444" },
        { id: "teal", key: "swatch_teal", hex: "#14b8a6" },
        { id: "rose", key: "swatch_rose", hex: "#ec4899" }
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

    // Qt QML requires ONE valid installed font family name (never CSS stacks)
    readonly property string mcFamily: mcFontRegular.status === FontLoader.Ready ? mcFontRegular.name : resolvedSansFont

    readonly property string displayFont: {
        if (uiFont === "minecraft" || uiFont === "pixel") return mcFamily
        if (uiFont === "mono") return resolvedMonoFont
        if (uiFont === "system") return ""
        if (uiFont === "custom") return resolvedCustomFont
        return resolvedSansFont
    }
    readonly property string bodyFont: {
        if (uiFont === "minecraft") return mcFamily
        if (uiFont === "mono") return resolvedMonoFont
        if (uiFont === "system") return ""
        if (uiFont === "custom") return resolvedCustomFont
        return resolvedSansFont
    }
    readonly property string monoFont: {
        if (uiFont === "minecraft") return mcFamily
        if (uiFont === "custom") return resolvedCustomFont
        return resolvedMonoFont
    }

    readonly property var _es: ({
        // Navigation & Header
        nav_instances: "Estancias",
        nav_discover: "Explorar",
        nav_mods: "Contenido",
        nav_settings: "Ajustes",
        new_instance: "Nueva Estancia",
        in_game_dot: "En partida · ",
        logs_short: "Logs",
        stop_short: "Detener",
        quick_acc_switch: "CAMBIO RÁPIDO DE CUENTA",
        manage_acc_skins: "Gestionar cuentas y skins...",
        acc_ms_official: "Microsoft Oficial",
        acc_elyby_short: "Ely.by Auth",
        acc_offline_short: "Perfil Offline",

        // Instances View
        search_instances: "Buscar estancia...",
        import_mrpack_title: "Importar archivo .mrpack / .zip",
        select_file: "Seleccionar archivo...",
        import_btn: "Importar",
        all: "Todos",
        favorites: "Favoritos",
        modpacks: "Modpacks",
        vanilla: "Vanilla",
        group: "Grupo",
        name_placeholder: "Nombre...",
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
        duplicate_label: "Duplicar",
        mem_java_title: "Asignación de Memoria y Java",
        mem_java_sub: "Parámetros de la máquina virtual activos para esta estancia",
        java_exec: "EJECUTABLE JAVA",
        java_autodetect: "Autodetectado según versión",
        jvm_args: "ARGUMENTOS JVM",
        jvm_default_profile: "-XX:+UseG1GC (Perfil predeterminado)",
        resolution: "RESOLUCIÓN",
        fullscreen_badge: " · Pantalla Completa",
        hooks_env_title: "Hooks de Ejecución y Entorno",
        hooks_env_sub: "Comandos previos al inicio y posteriores al cierre",
        pre_launch_caps: "PRE-LANZAMIENTO",
        post_exit_caps: "POST-CIERRE",
        none_label: "Ninguno",
        instances_empty_title: "Crea o selecciona una estancia para comenzar",
        instances_empty_group: "No encontramos estancias con ese filtro.",
        create_first_instance: "+ Crear Primera Estancia",
        drag_to_reorder: "Arrastra para reordenar",
        delete_instance_title: "Eliminar Estancia",
        delete_instance_confirm: "¿Estás seguro de eliminar permanentemente \"%1\" y todos sus archivos?",

        // Status Footer
        status_ready: "Listo",
        reload_session: "Recargar sesión",

        // Settings Global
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
        swatch_emerald: "Esmeralda",
        swatch_cobalt: "Cobalto",
        swatch_amber: "Ámbar",
        swatch_crimson: "Carmesí",
        swatch_teal: "Turquesa",
        swatch_rose: "Rosa Coral",
        typography_title: "Tipografía de la Interfaz",
        font_minecraft: "Minecraft (Oficial)",
        font_pixel: "Pixel Títulos + Sans",
        font_sans: "Sans Moderna",
        font_mono: "JetBrains Mono",
        font_system: "Sistema OS",
        font_custom: "Personalizada",
        font_custom_ph: "Nombre exacto de fuente (ej. Inter, Ubuntu)...",
        font_found: "Encontrada",
        font_not_found: "No encontrada en sistema",
        particles_title: "Partículas Oficiales de Minecraft",
        particles_sub: "Sprites pixel-art originales que emergen desde el borde inferior en reposo y al iniciar.",
        test_wave: "Probar ola",
        particle_toggle_main: "Activar sistema de partículas",
        particle_toggle_main_sub: "Habilita el lienzo global de partículas",
        particle_toggle_idle: "Flujo continuo en reposo",
        particle_toggle_idle_sub: "Partículas ascendiendo suavemente en el fondo",
        particle_toggle_burst: "Ola al pulsar Jugar",
        particle_toggle_burst_sub: "Olas de partículas al lanzar o instalar",
        particle_style: "Estilo de partículas",
        pack_cherry: "Flores de Cerezo",
        pack_crit: "Críticos",
        pack_potion: "Pociones",
        pack_enchant: "Runas de Mesa",
        pack_items: "Corazones & Notas",
        pack_all: "Mix Minecraft",
        density_label: "Densidad",
        density_subtle: "Sutil",
        density_normal: "Normal",
        density_vivid: "Vívido",
        lang_res_title: "Idioma y Resolución de Ventana",
        ui_scale_title: "Escala de la Interfaz",
        ui_scale_sub: "Reescala toda la interfaz para adaptarla a tu monitor o comodidad visual.",
        scale_compact: "Compacta",
        scale_standard: "Estándar",
        scale_comfortable: "Cómoda",
        scale_wide: "Amplia",
        width_px: "Ancho (px)",
        height_px: "Alto (px)",
        window_mode: "Modo de Ventana",
        fullscreen_opt: "Iniciar en Pantalla Completa (Fullscreen)",
        autoconnect_label: "Auto-conectar a Servidor (IP:Puerto)",
        autoconnect_ph: "Ej: play.hypixel.net:25565 (Opcional)",
        legal_title: "AVISO LEGAL Y MARCA REGISTRADA",
        legal_desc: "\"Minecraft\" es una marca registrada de Mojang Synergies AB. Ghostty Launcher es un proyecto independiente y no está afiliado con Mojang Studios ni Microsoft.",
        java_section_title: "Entornos Java Detectados y Descarga Oficial",
        rescan_jvms: "Re-escanear JVMs",
        scanning: "Escaneando...",
        java_path_ph: "Ruta al binario java (vacío = autodetectar según versión de Minecraft)",
        selected_badge: "SELECCIONADO",
        download_java_official: "Descargar Runtime Oficial (Adoptium Temurin / Azul Zulu)",
        installing_short: "Instalando...",
        install_java_prefix: "Instalar Java ",
        ram_section_title: "Asignación de Memoria RAM y Flags JVM",
        ram_max_label: "Memoria Máxima (-Xmx)",
        gc_profiles_title: "Perfiles de Recolector de Basura (GC) & Argumentos JVM",
        gc_g1: "G1GC (Estándar Aikar)",
        gc_shenandoah: "Shenandoah (Baja Latencia)",
        gc_zgc: "ZGC Generacional (Java 21+)",
        discord_title: "Discord Rich Presence Personalizado",
        discord_sub: "Muestra tu actividad de GhosttyLauncher en tiempo real dentro de Discord",
        discord_details_ph: "Detalles (ej. Jugando Minecraft)",
        discord_state_ph: "Estado secundario",
        discord_playing_game: "JUGANDO A UN JUEGO",
        hooks_net_title: "Hooks de Ejecución y Red",
        pre_launch_label: "Comando Pre-Lanzamiento",
        pre_launch_ph: "ej. gamemoderun, mangohud",
        post_exit_label: "Comando Post-Cierre",
        post_exit_ph: "ej. backup-world.sh",
        concurrent_dl: "Descargas simultáneas:",
        threads_unit: " hilos",

        // Discover View
        disc_featured: "DESTACADOS EN",
        disc_search_ph: "Buscar en ",
        disc_install: "Instalar",
        disc_versions: "Versiones",
        disc_loading: "Consultando catálogo de ",
        disc_loader_caps: "LOADER:",
        disc_sort_caps: "ORDEN:",
        disc_dest: "Destino: ",
        disc_mods: "Mods",
        disc_modpacks: "Modpacks",
        disc_textures: "Texturas",
        disc_shaders: "Shaders",
        disc_sort_downloads: "Populares",
        disc_sort_relevance: "Relevancia",
        disc_sort_updated: "Recientes",
        disc_no_desc: "Sin descripción disponible.",
        disc_ver_select: "Seleccionar versión de ",
        disc_downloads_suffix: " descargas",
        disc_install_ver: "Instalar",

        // Mods Manager
        mods_no_instance: "Sin estancia seleccionada",
        mods_active_caps: "ACTIVOS",
        mods_inactive_caps: "INACTIVOS",
        mods_size_caps: "PESO TOTAL",
        mods_tab_mods: "Mods (.jar)",
        mods_tab_res: "Texturas",
        mods_tab_shaders: "Shaders",
        mods_filter_placeholder: "Filtrar archivos...",
        mods_filter_enabled: "Activos",
        mods_filter_disabled: "Inactivos",
        mods_audit_btn: "Auditar Mods",
        mods_auditing: "Auditando...",
        mods_check_updates: "Buscar Actualizaciones",
        mods_checking: "Revisando...",
        mods_add_resources: "Añadir recursos",
        mods_folder_btn: "Carpeta",
        mods_empty: "No hay archivos en esta categoría todavía",
        mods_scanning: "Escaneando archivos locales...",
        mods_audit_ok: "Auditoría completada: Sin archivos corruptos, duplicados ni dependencias faltantes.",
        mods_audit_warn: "Auditoría de Mods: %1 observación(es)",

        // Account Modal
        acc_title: "ADMINISTRACIÓN DE CUENTAS",
        acc_sub: "Gestiona tus cuentas, skins y capas desde un solo lugar",
        acc_registered: "CUENTAS REGISTRADAS",
        acc_skin_studio: "ESTUDIO DE SKIN",
        acc_reload_session: "Recargar Sesión",
        acc_arm_geometry: "GEOMETRÍA DE BRAZOS",
        acc_classic_4px: "Clásico (4px)",
        acc_slim_3px: "Slim (3px)",
        acc_local_file: "ARCHIVO LOCAL (.PNG 64×64)",
        acc_upload_skin: "Subir Skin (.png)",
        acc_import_nick: "IMPORTAR POR NICK PREMIUM O URL",
        acc_import_ph: "ej. RaidenMercury, Technoblade o URL...",
        acc_apply: "Aplicar",
        acc_capes: "CAPAS DE LA CUENTA",
        acc_remove_cape: "Quitar capa",
        acc_capes_non_msa: "Solo disponible para cuentas Microsoft. Ely.by gestiona sus capas en su web.",
        acc_capes_empty: "Esta cuenta no tiene capas activas o Mojang limitó temporalmente la consulta.",
        acc_security_note: "Inyección automática de tokens MSA (`--accessToken`) y propiedades JVM de Ely.by (`-Dminecraft.api.*`).",
        acc_msa_official: "Autenticación Oficial Microsoft OAuth 2.0",
        acc_msa_btn: "Iniciar Sesión con Microsoft",
        acc_msa_code_prompt: "Introduce este código en microsoft.com/link:",
        acc_msa_open_link: "Abrir enlace",
        acc_msa_waiting: "Esperando autorización en el navegador...",
        acc_manual_show: "¿Vincular por Gamertag o Token directo?",
        acc_manual_hide: "Ocultar vinculación manual",
        acc_link_btn: "Vincular",
        acc_ely_user_ph: "Usuario o Correo de Ely.by...",
        acc_ely_pass_ph: "Contraseña...",
        acc_ely_2fa_ph: "2FA (opc)",
        acc_ely_connect: "Conectar con Ely.by",
        acc_offline_note: "Perfil Local Offline (UUID v3 Determinista)",
        acc_offline_ph: "Nombre de jugador...",
        acc_offline_create: "+ Crear",

        // Create Instance Modal
        create_title: "CREAR NUEVA ESTANCIA",
        create_sub: "Configura el motor, versión de Minecraft y memoria RAM dedicada",
        create_name_caps: "NOMBRE DE LA ESTANCIA",
        create_name_ph: "ej. Survival Técnico 1.21, Cobblemon, PvP...",
        create_loader_caps: "MODLOADER / MOTOR",
        create_version_caps: "VERSIÓN DE MINECRAFT",
        create_releases: "Releases",
        create_snapshots: "Snapshots",
        create_all_vers: "Todas",
        create_filter_ver_ph: "Filtrar versión (ej. 1.21.4, 1.20.1, 1.12.2)...",
        create_ram_caps: "MEMORIA RAM ASIGNADA",
        create_btn: "+ Crear Estancia",
        cancel: "Cancelar",
        loader_vanilla_desc: "Oficial Mojang",
        loader_fabric_desc: "Ligero & Moderno",
        loader_quilt_desc: "Fork Comunidad",
        loader_neoforge_desc: "Modpacks Modernos",
        loader_forge_desc: "Clásico & Legacy",
        loader_horizon_desc: "Cliente Nativo Rust",
        horizon_engine_badge: "Motor Nativo Horizon Rust",
        horizon_preparing: "Preparando...",
        horizon_ready: "Listo",
        horizon_setup: "Configurar",
        horizon_warning: "Se requiere descarga única del runtime Horizon desde GitHub.",

        // Instance Settings Modal
        inst_set_header: "AJUSTES DE ESTANCIA",
        inst_tab_general: "General",
        inst_tab_icons: "Iconos",
        inst_tab_java: "Java y Memoria",
        inst_tab_display: "Pantalla y Red",
        inst_name_label: "Nombre de la estancia",
        inst_group_label: "Grupo / Carpeta lógica",
        inst_group_ph: "ej. Modpacks, Técnico, PvP (vacío = sin grupo)",
        inst_fav_toggle: "Marcar como estancia favorita",
        inst_official_icons: "Iconos Oficiales de Minecraft",
        inst_upload_png: "Subir PNG propio...",
        inst_ram_max: "Memoria RAM Máxima (-Xmx)",
        inst_java_path: "Ruta Ejecutable Java",
        inst_java_ph: "Autodetectar según versión de Minecraft",
        inst_display_mode: "Modo de Pantalla",
        inst_fullscreen: "Pantalla Completa",

        // Logs & Confirm
        logs_title: "CONSOLA DE LOGS",
        logs_running: "Proceso activo en ejecución",
        logs_finished: "Proceso finalizado / latest.log",
        logs_diagnose: "Diagnosticar",
        logs_diagnosing: "Analizando...",
        logs_clear: "Limpiar",
        confirm_btn: "Confirmar",
        save_btn: "Guardar",
        rename_group_title: "Renombrar Grupo",
        rename_group_desc: "Nuevo nombre para el grupo \"%1\":",
        rename_group_ph: "Nuevo nombre...",
        rename_group_btn: "Renombrar",
        assign_group_title: "Asignar a Grupo",
        assign_group_desc: "Introduce el nombre del grupo para \"%1\":",
        assign_group_ph: "ej. Modpacks, Técnico...",

        // Context Menu
        ctx_new_instance: "Nueva Estancia",
        ctx_rename_group: "Renombrar Grupo...",
        ctx_delete_group: "Eliminar Grupo",
        ctx_import_modpack: "Importar .mrpack / .zip",
        ctx_cycle_theme: "Cambiar Tema",
        ctx_global_settings: "Configuración Global...",
        ctx_mod_update: "Actualizar archivo",
        ctx_mod_unpin: "Desfijar versión",
        ctx_mod_pin: "Fijar versión (Pin Lock)",
        ctx_mod_disable: "Desactivar en esta estancia",
        ctx_mod_enable: "Activar en esta estancia",
        ctx_open_parent_folder: "Abrir carpeta contenedora",
        ctx_mod_delete: "Eliminar archivo",
        ctx_stop_running: "Detener Estancia en Juego",
        ctx_play_prefix: "Jugar ",
        ctx_fav_remove: "Quitar de Favoritos",
        ctx_fav_add: "Añadir a Favoritos",
        ctx_assign_group: "Añadir a grupo...",
        ctx_change_icon: "Cambiar Icono...",
        ctx_duplicate: "Duplicar Estancia",
        ctx_delete_inst: "Eliminar Estancia",
        ctx_open_mods: "Gestor de Mods",
        ctx_open_discover: "Explorar Catálogo",
        ctx_inst_settings: "Ajustes de la Estancia",
        ctx_open_folder: "Abrir Carpeta de Archivos",
        ctx_accounts_skins: "Cuentas y Estudio de Skin...",
        ctx_logs_console: "Consola de Logs JVM"
    })

    readonly property var _en: ({
        nav_instances: "Instances",
        nav_discover: "Discover",
        nav_mods: "Content",
        nav_settings: "Settings",
        new_instance: "New Instance",
        in_game_dot: "In game · ",
        logs_short: "Logs",
        stop_short: "Stop",
        quick_acc_switch: "QUICK ACCOUNT SWITCH",
        manage_acc_skins: "Manage accounts & skins...",
        acc_ms_official: "Official Microsoft",
        acc_elyby_short: "Ely.by Auth",
        acc_offline_short: "Offline Profile",

        search_instances: "Search instances...",
        import_mrpack_title: "Import .mrpack / .zip modpack",
        select_file: "Select file...",
        import_btn: "Import",
        all: "All",
        favorites: "Favorites",
        modpacks: "Modpacks",
        vanilla: "Vanilla",
        group: "Group",
        name_placeholder: "Name...",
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
        duplicate_label: "Duplicate",
        mem_java_title: "Memory & Java Allocation",
        mem_java_sub: "Active virtual machine parameters for this instance",
        java_exec: "JAVA EXECUTABLE",
        java_autodetect: "Auto-detected by version",
        jvm_args: "JVM ARGUMENTS",
        jvm_default_profile: "-XX:+UseG1GC (Default profile)",
        resolution: "RESOLUTION",
        fullscreen_badge: " · Fullscreen",
        hooks_env_title: "Execution Hooks & Environment",
        hooks_env_sub: "Pre-launch and post-exit commands",
        pre_launch_caps: "PRE-LAUNCH",
        post_exit_caps: "POST-EXIT",
        none_label: "None",
        instances_empty_title: "Create or select an instance to get started",
        instances_empty_group: "No instances match this filter.",
        create_first_instance: "+ Create First Instance",
        drag_to_reorder: "Drag to reorder",
        delete_instance_title: "Delete Instance",
        delete_instance_confirm: "Are you sure you want to permanently delete \"%1\" and all its files?",

        status_ready: "Ready",
        reload_session: "Reload session",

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
        swatch_emerald: "Emerald",
        swatch_cobalt: "Cobalt",
        swatch_amber: "Amber",
        swatch_crimson: "Crimson",
        swatch_teal: "Teal",
        swatch_rose: "Coral Rose",
        typography_title: "Interface Typography",
        font_minecraft: "Minecraft (Official)",
        font_pixel: "Pixel Headings + Sans",
        font_sans: "Modern Sans",
        font_mono: "JetBrains Mono",
        font_system: "System Font",
        font_custom: "Custom",
        font_custom_ph: "Exact font family name (e.g. Inter, Ubuntu)...",
        font_found: "Installed",
        font_not_found: "Not found on system",
        particles_title: "Official Minecraft Particles",
        particles_sub: "Original pixel-art sprites rising from the bottom edge on idle and launch.",
        test_wave: "Test Wave",
        particle_toggle_main: "Enable particle engine",
        particle_toggle_main_sub: "Enables the global particle backdrop",
        particle_toggle_idle: "Continuous ambient flow",
        particle_toggle_idle_sub: "Gentle rising particles in the background",
        particle_toggle_burst: "Wave burst on Play",
        particle_toggle_burst_sub: "Rising particle waves when launching or installing",
        particle_style: "Particle style",
        pack_cherry: "Cherry Blossoms",
        pack_crit: "Critical Hits",
        pack_potion: "Potion Swirls",
        pack_enchant: "Enchantment Runes",
        pack_items: "Hearts & Notes",
        pack_all: "Minecraft Mix",
        density_label: "Density",
        density_subtle: "Subtle",
        density_normal: "Normal",
        density_vivid: "Vivid",
        lang_res_title: "Language & Window Resolution",
        ui_scale_title: "Interface Scale",
        ui_scale_sub: "Dynamically rescales the entire interface to fit your monitor or preference.",
        scale_compact: "Compact",
        scale_standard: "Standard",
        scale_comfortable: "Comfortable",
        scale_wide: "Large",
        width_px: "Width (px)",
        height_px: "Height (px)",
        window_mode: "Window Mode",
        fullscreen_opt: "Launch in Fullscreen mode",
        autoconnect_label: "Auto-Connect to Server (IP:Port)",
        autoconnect_ph: "e.g. play.hypixel.net:25565 (Optional)",
        legal_title: "LEGAL NOTICE & TRADEMARK",
        legal_desc: "\"Minecraft\" is a trademark of Mojang Synergies AB. Ghostty Launcher is an independent project not affiliated with Mojang Studios or Microsoft.",
        java_section_title: "Detected Java Runtimes & Official Download",
        rescan_jvms: "Re-scan JVMs",
        scanning: "Scanning...",
        java_path_ph: "Path to java binary (blank = auto-detect per Minecraft version)",
        selected_badge: "SELECTED",
        download_java_official: "Download Official Runtime (Adoptium Temurin / Azul Zulu)",
        installing_short: "Installing...",
        install_java_prefix: "Install Java ",
        ram_section_title: "RAM Memory Allocation & JVM Flags",
        ram_max_label: "Maximum Memory (-Xmx)",
        gc_profiles_title: "Garbage Collector (GC) Profiles & JVM Arguments",
        gc_g1: "G1GC (Aikar Standard)",
        gc_shenandoah: "Shenandoah (Low Latency)",
        gc_zgc: "Generational ZGC (Java 21+)",
        discord_title: "Custom Discord Rich Presence",
        discord_sub: "Showcase your live GhosttyLauncher activity inside Discord",
        discord_details_ph: "Details (e.g. Playing Minecraft)",
        discord_state_ph: "Secondary state",
        discord_playing_game: "PLAYING A GAME",
        hooks_net_title: "Execution Hooks & Networking",
        pre_launch_label: "Pre-Launch Command",
        pre_launch_ph: "e.g. gamemoderun, mangohud",
        post_exit_label: "Post-Exit Command",
        post_exit_ph: "e.g. backup-world.sh",
        concurrent_dl: "Concurrent downloads:",
        threads_unit: " threads",

        disc_featured: "FEATURED IN",
        disc_search_ph: "Search in ",
        disc_install: "Install",
        disc_versions: "Versions",
        disc_loading: "Fetching catalog from ",
        disc_loader_caps: "LOADER:",
        disc_sort_caps: "SORT:",
        disc_dest: "Target: ",
        disc_mods: "Mods",
        disc_modpacks: "Modpacks",
        disc_textures: "Textures",
        disc_shaders: "Shaders",
        disc_sort_downloads: "Popular",
        disc_sort_relevance: "Relevance",
        disc_sort_updated: "Recent",
        disc_no_desc: "No description available.",
        disc_ver_select: "Select version for ",
        disc_downloads_suffix: " downloads",
        disc_install_ver: "Install",

        mods_no_instance: "No instance selected",
        mods_active_caps: "ACTIVE",
        mods_inactive_caps: "INACTIVE",
        mods_size_caps: "TOTAL SIZE",
        mods_tab_mods: "Mods (.jar)",
        mods_tab_res: "Resource Packs",
        mods_tab_shaders: "Shaders",
        mods_filter_placeholder: "Filter files...",
        mods_filter_enabled: "Enabled",
        mods_filter_disabled: "Disabled",
        mods_audit_btn: "Audit Mods",
        mods_auditing: "Auditing...",
        mods_check_updates: "Check Updates",
        mods_checking: "Checking...",
        mods_add_resources: "Add resources",
        mods_folder_btn: "Folder",
        mods_empty: "No items in this category yet",
        mods_scanning: "Scanning local files...",
        mods_audit_ok: "Audit complete: No corrupted, duplicate, or missing dependency files found.",
        mods_audit_warn: "Mod Audit: %1 notice(s)",

        acc_title: "ACCOUNT MANAGEMENT",
        acc_sub: "Manage your accounts, skins and capes from a single place",
        acc_registered: "REGISTERED ACCOUNTS",
        acc_skin_studio: "SKIN STUDIO",
        acc_reload_session: "Reload Session",
        acc_arm_geometry: "ARM GEOMETRY",
        acc_classic_4px: "Classic (4px)",
        acc_slim_3px: "Slim (3px)",
        acc_local_file: "LOCAL FILE (.PNG 64×64)",
        acc_upload_skin: "Upload Skin (.png)",
        acc_import_nick: "IMPORT BY PREMIUM NICK OR URL",
        acc_import_ph: "e.g. RaidenMercury, Technoblade or URL...",
        acc_apply: "Apply",
        acc_capes: "ACCOUNT CAPES",
        acc_remove_cape: "Remove cape",
        acc_capes_non_msa: "Only available for Microsoft accounts. Ely.by manages capes on its website.",
        acc_capes_empty: "This account has no active capes or Mojang rate-limited the request.",
        acc_security_note: "Automatic injection of MSA tokens (`--accessToken`) and Ely.by JVM flags (`-Dminecraft.api.*`).",
        acc_msa_official: "Official Microsoft OAuth 2.0 Authentication",
        acc_msa_btn: "Sign in with Microsoft",
        acc_msa_code_prompt: "Enter this code at microsoft.com/link:",
        acc_msa_open_link: "Open link",
        acc_msa_waiting: "Waiting for browser authorization...",
        acc_manual_show: "Link via Gamertag or direct Token?",
        acc_manual_hide: "Hide manual link",
        acc_link_btn: "Link",
        acc_ely_user_ph: "Ely.by Username or Email...",
        acc_ely_pass_ph: "Password...",
        acc_ely_2fa_ph: "2FA (opt)",
        acc_ely_connect: "Sign in with Ely.by",
        acc_offline_note: "Local Offline Profile (Deterministic UUID v3)",
        acc_offline_ph: "Player name...",
        acc_offline_create: "+ Create",

        create_title: "CREATE NEW INSTANCE",
        create_sub: "Configure loader engine, Minecraft version and dedicated RAM",
        create_name_caps: "INSTANCE NAME",
        create_name_ph: "e.g. Technical Survival 1.21, Cobblemon, PvP...",
        create_loader_caps: "MODLOADER / ENGINE",
        create_version_caps: "MINECRAFT VERSION",
        create_releases: "Releases",
        create_snapshots: "Snapshots",
        create_all_vers: "All",
        create_filter_ver_ph: "Filter version (e.g. 1.21.4, 1.20.1, 1.12.2)...",
        create_ram_caps: "ALLOCATED RAM MEMORY",
        create_btn: "+ Create Instance",
        cancel: "Cancel",
        loader_vanilla_desc: "Official Mojang",
        loader_fabric_desc: "Light & Modern",
        loader_quilt_desc: "Community Fork",
        loader_neoforge_desc: "Modern Modpacks",
        loader_forge_desc: "Classic & Legacy",
        loader_horizon_desc: "Native Rust Client",
        horizon_engine_badge: "Horizon Rust Native Engine",
        horizon_preparing: "Preparing...",
        horizon_ready: "Ready",
        horizon_setup: "Setup",
        horizon_warning: "Requires one-time Horizon runtime download from GitHub.",

        inst_set_header: "INSTANCE SETTINGS",
        inst_tab_general: "General",
        inst_tab_icons: "Icons",
        inst_tab_java: "Java & Memory",
        inst_tab_display: "Display & Net",
        inst_name_label: "Instance Name",
        inst_group_label: "Group / Logical Folder",
        inst_group_ph: "e.g. Modpacks, Technical, PvP (blank = ungrouped)",
        inst_fav_toggle: "Mark as favorite instance",
        inst_official_icons: "Official Minecraft Icons",
        inst_upload_png: "Upload custom PNG...",
        inst_ram_max: "Maximum RAM (-Xmx)",
        inst_java_path: "Java Executable Path",
        inst_java_ph: "Auto-detect per Minecraft version",
        inst_display_mode: "Display Mode",
        inst_fullscreen: "Fullscreen",

        logs_title: "OUTPUT CONSOLE",
        logs_running: "Active process running",
        logs_finished: "Process finished / latest.log",
        logs_diagnose: "Diagnose",
        logs_diagnosing: "Analyzing...",
        logs_clear: "Clear",
        confirm_btn: "Confirm",
        save_btn: "Save",
        rename_group_title: "Rename Group",
        rename_group_desc: "New name for group \"%1\":",
        rename_group_ph: "New name...",
        rename_group_btn: "Rename",
        assign_group_title: "Assign to Group",
        assign_group_desc: "Enter the group name for \"%1\":",
        assign_group_ph: "e.g. Modpacks, Technical...",

        ctx_new_instance: "New Instance",
        ctx_rename_group: "Rename Group...",
        ctx_delete_group: "Delete Group",
        ctx_import_modpack: "Import .mrpack / .zip",
        ctx_cycle_theme: "Cycle Theme",
        ctx_global_settings: "Global Settings...",
        ctx_mod_update: "Update file",
        ctx_mod_unpin: "Unpin version",
        ctx_mod_pin: "Pin version (Pin Lock)",
        ctx_mod_disable: "Disable in this instance",
        ctx_mod_enable: "Enable in this instance",
        ctx_open_parent_folder: "Open containing folder",
        ctx_mod_delete: "Delete file",
        ctx_stop_running: "Stop Running Instance",
        ctx_play_prefix: "Play ",
        ctx_fav_remove: "Remove from Favorites",
        ctx_fav_add: "Add to Favorites",
        ctx_assign_group: "Assign to group...",
        ctx_change_icon: "Change Icon...",
        ctx_duplicate: "Duplicate Instance",
        ctx_delete_inst: "Delete Instance",
        ctx_open_mods: "Mods Manager",
        ctx_open_discover: "Browse Catalog",
        ctx_inst_settings: "Instance Settings",
        ctx_open_folder: "Open Files Folder",
        ctx_accounts_skins: "Accounts & Skin Studio...",
        ctx_logs_console: "JVM Output Console"
    })

    function tr(key) {
        var dict = language === "en" ? _en : _es
        return dict[key] !== undefined ? dict[key] : key
    }

    function trFmt(key, arg1) {
        return tr(key).replace("%1", arg1 || "")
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
