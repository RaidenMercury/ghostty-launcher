use cxx_qt_build::{CxxQtBuilder, QmlModule};
use qt_build_utils::QResourceFile;

const PARTICLE_FILES: &[&str] = &[
    "cherry_0.png",
    "cherry_1.png",
    "cherry_2.png",
    "cherry_3.png",
    "cherry_4.png",
    "cherry_5.png",
    "cherry_6.png",
    "cherry_7.png",
    "critical_hit.png",
    "effect_0.png",
    "effect_1.png",
    "effect_2.png",
    "effect_3.png",
    "effect_4.png",
    "effect_5.png",
    "effect_6.png",
    "enchanted_hit.png",
    "heart.png",
    "note.png",
    "sga_a.png",
    "sga_c.png",
    "sga_e.png",
    "sga_g.png",
    "sga_m.png",
    "sga_r.png",
    "sga_x.png",
];

const MINECRAFT_ICON_FILES: &[&str] = &[
    "amethyst_shard.png",
    "apple.png",
    "blaze_rod.png",
    "book.png",
    "bookshelf.png",
    "bow.png",
    "bread.png",
    "chest_minecart.png",
    "cookie.png",
    "crafting_table_front.png",
    "diamond_axe.png",
    "diamond_pickaxe.png",
    "diamond.png",
    "diamond_shovel.png",
    "diamond_sword.png",
    "elytra.png",
    "emerald.png",
    "enchanted_book.png",
    "ender_pearl.png",
    "experience_bottle.png",
    "firework_rocket.png",
    "furnace_front.png",
    "golden_apple.png",
    "gold_ingot.png",
    "heart_of_the_sea.png",
    "iron_ingot.png",
    "netherite_ingot.png",
    "netherite_sword.png",
    "nether_star.png",
    "oak_sapling.png",
    "potion.png",
    "redstone.png",
    "splash_potion.png",
    "tnt_minecart.png",
    "tnt_side.png",
    "totem_of_undying.png",
    "trident.png",
];

fn main() {
    let mut files = vec![
        QResourceFile::new("assets/ghostty.png").alias("assets/ghostty.png"),
        QResourceFile::new("assets/ghostty-96.png").alias("assets/ghostty-96.png"),
        QResourceFile::new("assets/ghostty-160.png").alias("assets/ghostty-160.png"),
        QResourceFile::new("assets/ghostty-256.png").alias("assets/ghostty-256.png"),
        QResourceFile::new("assets/minecraft-icon.png").alias("assets/minecraft-icon.png"),
        QResourceFile::new("assets/steve.png").alias("assets/steve.png"),
        QResourceFile::new("assets/shaders/pointer_glow.frag.qsb")
            .alias("shaders/pointer_glow.frag.qsb"),
        QResourceFile::new("assets/shaders/soft_glow.frag.qsb").alias("shaders/soft_glow.frag.qsb"),
        QResourceFile::new("assets/fonts/Minecraft.otf").alias("fonts/Minecraft.otf"),
        QResourceFile::new("assets/fonts/Minecraft-Bold.otf").alias("fonts/Minecraft-Bold.otf"),
        QResourceFile::new("assets/fonts/Inter-Regular.otf").alias("fonts/Inter-Regular.otf"),
        QResourceFile::new("assets/fonts/Inter-Medium.otf").alias("fonts/Inter-Medium.otf"),
        QResourceFile::new("assets/fonts/Inter-SemiBold.otf").alias("fonts/Inter-SemiBold.otf"),
        QResourceFile::new("assets/fonts/Inter-Bold.otf").alias("fonts/Inter-Bold.otf"),
        QResourceFile::new("assets/fonts/Inter-ExtraBold.otf").alias("fonts/Inter-ExtraBold.otf"),
        QResourceFile::new("assets/fonts/JetBrainsMono-Regular.ttf")
            .alias("fonts/JetBrainsMono-Regular.ttf"),
        QResourceFile::new("assets/fonts/JetBrainsMono-Medium.ttf")
            .alias("fonts/JetBrainsMono-Medium.ttf"),
        QResourceFile::new("assets/fonts/JetBrainsMono-Bold.ttf")
            .alias("fonts/JetBrainsMono-Bold.ttf"),
        QResourceFile::new("assets/fonts/Silkscreen-Regular.ttf")
            .alias("fonts/Silkscreen-Regular.ttf"),
        QResourceFile::new("assets/fonts/Silkscreen-Bold.ttf").alias("fonts/Silkscreen-Bold.ttf"),
    ];

    for p in PARTICLE_FILES {
        let src = format!("assets/particles/{p}");
        let alias = format!("particles/{p}");
        files.push(QResourceFile::new(&src).alias(&alias));
    }

    for icon in MINECRAFT_ICON_FILES {
        let src = format!("assets/icons/minecraft/{icon}");
        let alias = format!("icons/minecraft/{icon}");
        files.push(QResourceFile::new(&src).alias(&alias));
    }

    let builder = CxxQtBuilder::new_qml_module(
        QmlModule::new("com.ghostty.launcher")
            .version(1, 0)
            .qml_files([
                "qml/I18n.qml",
                "qml/Theme.qml",
                "qml/SoftGlow.qml",
                "qml/atoms/BackdropBlur.qml",
                "qml/atoms/PointerGlow.qml",
                "qml/atoms/GhostButton.qml",
                "qml/atoms/GlassInput.qml",
                "qml/atoms/GlassSelect.qml",
                "qml/atoms/PillFilter.qml",
                "qml/atoms/SegmentedControl.qml",
                "qml/atoms/FilePickerModal.qml",
                "qml/atoms/AccordionSection.qml",
                "qml/atoms/ModalShell.qml",
                "qml/atoms/AccountQuickPopover.qml",
                "qml/atoms/InstanceSidebarCard.qml",
                "qml/settings/SettingsSidebar.qml",
                "qml/settings/SettingsGeneralTab.qml",
                "qml/settings/SettingsAppearanceTab.qml",
                "qml/settings/SettingsSystemTabs.qml",
                "qml/Icon.qml",
                "qml/GhosttyMascot.qml",
                "qml/InstanceIcon.qml",
                "qml/PlayerHead.qml",
                "qml/MinecraftParticlesCanvas.qml",
                "qml/HeroMovingCanvas.qml",
                "qml/SideNavRail.qml",
                "qml/DynamicIslandHeader.qml",
                "qml/StatusFooterDock.qml",
                "qml/InstancesView.qml",
                "qml/DiscoverView.qml",
                "qml/ModsManagerView.qml",
                "qml/SettingsView.qml",
                "qml/JavaManagerModal.qml",
                "qml/CreateInstanceModal.qml",
                "qml/InstanceSettingsModal.qml",
                "qml/AccountModal.qml",
                "qml/SkinViewer3D.qml",
                "qml/GameLogsModal.qml",
                "qml/ContextMenu.qml",
                "qml/ConfirmModal.qml",
                "qml/ToastOverlay.qml",
                "qml/Main.qml",
            ]),
    )
    .qrc_resources(files)
    .files([
        "src/controller.rs",
        "src/instances_model.rs",
        "src/clipboard.rs",
    ]);
    // SAFETY: cc_builder only registers a local C++ source file for Qt clipboard access.
    unsafe {
        builder.cc_builder(|cc| {
            cc.file("src/clipboard_helper.cpp");
        })
    }
    .build();
}
