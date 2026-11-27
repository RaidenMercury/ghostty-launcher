import QtQuick
import QtQuick.Layouts
import ".."
import "../atoms"

ColumnLayout {
    id: root
    property var theme
    property var controller
    property string section: "java"
    property var javaRuntimes: []
    property string selectedJavaPath: ""
    property string selectedJavaVendor: "temurin"
    property int minRamMb: 1024
    property int maxRamMb: 4096
    property string jvmArgs: ""
    property bool discordEnabled: true
    property string discordDetails: ""
    property string discordState: ""
    property int concurrentDownloads: 10
    property int quickJavaMajor: 21

    signal updateJavaPath(string p)
    signal updateVendor(string v)
    signal updateMinRam(int mb)
    signal updateMaxRam(int mb)
    signal updateJvmArgs(string a)
    signal toggleDiscord()
    signal updateDiscordDetails(string d)
    signal updateDiscordState(string s)
    signal updateConcurrent(int n)
    signal openJavaManager()
    signal browseJava()

    readonly property var availableJavaReleases: {
        try {
            var arr = JSON.parse(controller ? controller.java_releases_json : "[8,11,17,21,24,25,26,27]")
            return Array.isArray(arr) && arr.length > 0 ? arr : [8, 11, 17, 21, 24, 25, 26, 27]
        } catch (e) {
            return [8, 11, 17, 21, 24, 25, 26, 27]
        }
    }

    spacing: 16

    // JAVA RUNTIME
    ColumnLayout {
        visible: root.section === "java"
        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 12
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.theme ? root.theme.tr("java_detected_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("java_detected_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
            }
            GhostButton {
                theme: root.theme; buttonHeight: 34; iconName: "refresh"
                text: (root.controller && root.controller.is_scanning_java) ? (root.theme ? root.theme.tr("scanning") : "") : (root.theme ? root.theme.tr("java_autodetect_btn") : "")
                onClicked: if (root.controller) root.controller.detect_java()
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            GlassInput { Layout.fillWidth: true; Layout.minimumWidth: 0; theme: root.theme; monospace: true; placeholderText: "/usr/lib/jvm/java-25-temurin/bin/java"; text: root.selectedJavaPath; onEdited: function(v) { root.updateJavaPath(v) } }
            GhostButton {
                theme: root.theme; buttonHeight: 38; cornerRadius: 10; iconName: "folder"
                text: root.theme ? root.theme.tr("java_browse") : ""
                onClicked: root.browseJava()
            }
        }
        Repeater {
            model: root.javaRuntimes
            delegate: Rectangle {
                id: rtItem
                required property var modelData
                Layout.fillWidth: true; Layout.preferredHeight: 48; radius: 10; clip: true
                readonly property bool act: root.selectedJavaPath === modelData.path
                readonly property bool isJdk: !!modelData.has_javac
                color: act ? (root.theme ? root.theme.accentSoft : "#2210b981") : (rtArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                border.width: 1
                border.color: act ? (root.theme ? root.theme.accent : "#10b981") : (rtArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.38) : "#44ffffff") : "#12ffffff")
                scale: rtArea.pressed ? 0.985 : 1.0
                Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                PointerGlow {
                    theme: root.theme; enabledGlow: !rtItem.act; cornerRadius: 10; glowRadius: 100; maxOpacity: 0.22
                    activeOverride: rtArea.containsMouse; manualX: rtArea.containsMouse ? rtArea.mouseX : -1; manualY: rtArea.containsMouse ? rtArea.mouseY : -1
                }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                    Icon { Layout.preferredWidth: 15; Layout.preferredHeight: 15; name: "cpu"; color: rtItem.act ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af" }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Java " + (modelData.major_version || "?") + ((modelData.version || modelData.vendor) ? (" · " + (modelData.version || modelData.vendor)) : ""); color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; elide: Text.ElideMiddle; text: modelData.path || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10 }
                    }
                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: kindLbl.implicitWidth + 12
                        radius: 6
                        color: rtItem.isJdk ? "#2210b981" : "#18ffffff"
                        border.width: 1
                        border.color: rtItem.isJdk ? "#5510b981" : "#22ffffff"
                        Text {
                            id: kindLbl
                            anchors.centerIn: parent
                            text: rtItem.isJdk ? "JDK" : "JRE"
                            color: rtItem.isJdk ? "#6ee7b7" : "#9ca3af"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }
                }
                MouseArea { id: rtArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.updateJavaPath(modelData.path) }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: javaBoxCol.implicitHeight + 24
            radius: 12
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#14ffffff"

            ColumnLayout {
                id: javaBoxCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.theme ? root.theme.tr("java_manager_card_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("java_manager_card_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    }
                    GhostButton {
                        theme: root.theme
                        variant: "accent_subtle"
                        buttonHeight: 34
                        cornerRadius: 9
                        iconName: "layers"
                        text: root.theme ? root.theme.tr("java_manager_open_btn") : ""
                        onClicked: root.openJavaManager()
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [
                            { major: 8,  text: "JDK 8 LTS",    useKey: "" },
                            { major: 17, text: "JDK 17 LTS",   useKey: "" },
                            { major: 21, text: "JDK 21 LTS",   useKey: "" },
                            { major: 25, text: "",             useKey: "java_quick_horizon" }
                        ]
                        delegate: GhostButton {
                            required property var modelData
                            theme: root.theme; buttonHeight: 32; pixelSize: 11
                            iconName: (root.controller && root.controller.is_downloading_java) ? "loader" : "download"
                            spinning: !!(root.controller && root.controller.is_downloading_java)
                            enabledButton: !(root.controller && root.controller.is_downloading_java)
                            text: modelData.useKey.length > 0 ? (root.theme ? root.theme.tr(modelData.useKey) : "") : modelData.text
                            onClicked: if (root.controller) root.controller.download_java_runtime(root.selectedJavaVendor, modelData.major)
                        }
                    }
                }
            }
        }
    }

    // MEMORIA RAM Y JVM
    ColumnLayout {
        visible: root.section === "memory"
        Layout.fillWidth: true; spacing: 14
        Text { text: root.theme ? root.theme.tr("ram_section_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
        RowLayout {
            Layout.fillWidth: true; spacing: 14
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("ram_min_mb") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    Text { text: (root.minRamMb / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.Bold }
                }
                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 38
                    monospace: true
                    placeholderText: "1024"
                    text: "" + root.minRamMb
                    onEdited: function(v) {
                        var digits = v.replace(/[^0-9]/g, "")
                        var n = parseInt(digits, 10)
                        if (!isNaN(n) && n >= 256) root.updateMinRam(Math.min(65536, n))
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("ram_max_mb") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                    Text { text: (root.maxRamMb / 1024).toFixed(1) + " GB"; color: root.theme ? root.theme.accent : "#10b981"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.features: root.theme ? root.theme.tnumFeatures : ({}); font.pixelSize: 11; font.weight: Font.Bold }
                }
                GlassInput {
                    Layout.fillWidth: true
                    theme: root.theme
                    boxHeight: 38
                    monospace: true
                    placeholderText: "4096"
                    text: "" + root.maxRamMb
                    onEdited: function(v) {
                        var digits = v.replace(/[^0-9]/g, "")
                        var n = parseInt(digits, 10)
                        if (!isNaN(n) && n >= 512) root.updateMaxRam(Math.min(65536, n))
                    }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }
        Text { text: root.theme ? root.theme.tr("gc_profiles_caps") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold }
        Row {
            spacing: 8
            PillFilter { theme: root.theme; label: root.theme ? root.theme.tr("gc_g1") : ""; active: root.jvmArgs.indexOf("UseG1GC") >= 0; onClicked: root.updateJvmArgs("-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=200") }
            PillFilter { theme: root.theme; label: root.theme ? root.theme.tr("gc_zgc") : ""; active: root.jvmArgs.indexOf("UseZGC") >= 0; onClicked: root.updateJvmArgs("-XX:+UseZGC -XX:+ZGenerational -XX:+AlwaysPreTouch") }
            PillFilter { theme: root.theme; label: root.theme ? root.theme.tr("gc_shenandoah") : ""; active: root.jvmArgs.indexOf("UseShenandoahGC") >= 0; onClicked: root.updateJvmArgs("-XX:+UseShenandoahGC") }
        }
        GlassInput { Layout.fillWidth: true; theme: root.theme; monospace: true; text: root.jvmArgs; onEdited: function(v) { root.updateJvmArgs(v) } }
    }

    // DISCORD RPC + VISTA PREVIA EN VIVO
    ColumnLayout {
        visible: root.section === "discord"
        Layout.fillWidth: true; spacing: 14
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("discord_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
            PillFilter { theme: root.theme; filledAccent: true; label: root.discordEnabled ? (root.theme ? root.theme.tr("discord_enabled") : "") : (root.theme ? root.theme.tr("discord_disabled") : ""); active: root.discordEnabled; onClicked: root.toggleDiscord() }
        }
        Text { text: root.theme ? root.theme.tr("discord_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }

        RowLayout {
            Layout.fillWidth: true; spacing: 14
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                Text { text: root.theme ? root.theme.tr("discord_details_label") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: root.discordDetails; onEdited: function(v) { root.updateDiscordDetails(v) } }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 1; spacing: 6
                Text { text: root.theme ? root.theme.tr("discord_state_label") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                GlassInput { Layout.fillWidth: true; theme: root.theme; boxHeight: 38; text: root.discordState; onEdited: function(v) { root.updateDiscordState(v) } }
            }
        }

        // Vista previa realista estilo Discord Activity Card
        Rectangle {
            Layout.fillWidth: true
            Layout.maximumWidth: 440
            Layout.preferredHeight: 92
            radius: 12
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderSubtle : "#14ffffff"
            opacity: root.discordEnabled ? 1.0 : 0.45
            Behavior on opacity { NumberAnimation { duration: 160 } }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14

                Item {
                    Layout.preferredWidth: 62; Layout.preferredHeight: 62
                    Rectangle {
                        anchors.fill: parent; radius: 11; color: "#77000000"
                        border.width: 1; border.color: "#1affffff"
                        GhosttyMascot { anchors.centerIn: parent; theme: root.theme; size: "sm"; mood: "happy"; showFrame: false }
                    }
                    Rectangle {
                        width: 14; height: 14; radius: 7
                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: -2; anchors.bottomMargin: -2
                        color: root.theme ? root.theme.spectralMint : "#10b981"
                        border.width: 2.5; border.color: root.theme ? root.theme.bgSurface : "#12151b"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text {
                        text: root.theme ? root.theme.tr("discord_playing_game") : "JUGANDO A UN JUEGO"
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 0.6
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.discordDetails.length > 0 ? root.discordDetails : "GhosttyLauncher"
                        color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold; elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.discordState.length > 0 ? root.discordState : (root.theme ? root.theme.tr("discord_state_default") : "")
                        color: "#e2e7ef"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; elide: Text.ElideRight
                    }
                    Text {
                        text: "00:42:18"
                        color: root.theme ? root.theme.spectralMint : "#10b981"
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.features: root.theme ? root.theme.tnumFeatures : ({})
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    // AVANZADO (Descargas concurrentes + Almacenamiento/Caché + Motor Horizon)
    ColumnLayout {
        visible: root.section === "advanced"
        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 14

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: dlCardCol.implicitHeight + 28
            radius: 12
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#12ffffff"

            ColumnLayout {
                id: dlCardCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text { text: root.theme ? root.theme.tr("concurrent_dl_caps") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                    Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("concurrent_dl_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [4, 8, 10, 12, 16, 24]
                        delegate: PillFilter { required property int modelData; theme: root.theme; label: modelData + (root.theme ? root.theme.tr("threads_unit") : ""); active: root.concurrentDownloads === modelData; onClicked: root.updateConcurrent(modelData) }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: storeCardCol.implicitHeight + 28
            radius: 12
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#12ffffff"

            ColumnLayout {
                id: storeCardCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text { text: root.theme ? root.theme.tr("adv_storage_title") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                    Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("adv_storage_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    GhostButton {
                        theme: root.theme; variant: "ghost"; buttonHeight: 32; cornerRadius: 8; iconName: "folder"; pixelSize: 11
                        text: root.theme ? root.theme.tr("adv_open_runtimes") : ""
                        onClicked: if (root.controller) root.controller.open_runtimes_folder()
                    }
                    GhostButton {
                        theme: root.theme; variant: "ghost"; buttonHeight: 32; cornerRadius: 8; iconName: "trash"; pixelSize: 11
                        text: root.theme ? root.theme.tr("adv_clear_cache") : ""
                        onClicked: if (root.controller) root.controller.clear_launcher_cache()
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: hznCardCol.implicitHeight + 28
            radius: 12
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#12ffffff"

            RowLayout {
                id: hznCardCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                    Text { text: root.theme ? root.theme.tr("adv_horizon_tools") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 13; font.weight: Font.Bold }
                    Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.theme ? root.theme.tr("adv_horizon_sub") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11 }
                }

                GhostButton {
                    theme: root.theme; variant: "accent_subtle"; buttonHeight: 32; cornerRadius: 8
                    iconName: (root.controller && root.controller.is_preparing_horizon) ? "loader" : "refresh"
                    spinning: !!(root.controller && root.controller.is_preparing_horizon)
                    enabledButton: !(root.controller && root.controller.is_preparing_horizon)
                    pixelSize: 11
                    text: root.theme ? root.theme.tr("adv_horizon_reinstall") : ""
                    onClicked: if (root.controller) root.controller.prepare_horizon_runtime(true, true)
                }
            }
        }
    }
}
