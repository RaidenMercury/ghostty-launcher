import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller
    signal requestSkinPicker()

    modalWidth: 860
    modalMaxHeight: 640
    modalHeight: Math.min(root.height > 80 ? (root.height - 44) : 620, 620)
    title: root.theme ? root.theme.tr("acc_title") : "ADMINISTRACIÓN DE CUENTAS"
    subtitle: root.theme ? root.theme.tr("acc_subtitle") : "Gestiona tus cuentas, skins y capas desde un solo lugar"
    headerIcon: "user"
    onCloseRequested: root.isOpen = false

    property string authTab: "microsoft" // "microsoft" | "elyby" | "offline"
    property string offlineName: ""
    property string elyUser: ""
    property string elyPass: ""
    property string elyTotp: ""
    property string msaIdentifier: ""
    property bool showManualMsa: false
    property string skinInput: ""

    readonly property var accountsList: {
        try { return JSON.parse(controller ? controller.accounts_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var capesList: {
        try { return JSON.parse(controller ? controller.capes_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var deviceCode: {
        try {
            var raw = controller ? controller.device_code_json : ""
            return raw && raw.length > 2 ? JSON.parse(raw) : null
        } catch (e) { return null }
    }
    readonly property string activeCapeUrl: {
        for (var i = 0; i < capesList.length; i++) if (capesList[i].active) return capesList[i].url || ""
        return ""
    }

    onIsOpenChanged: {
        if (isOpen && controller && controller.active_account_id.length > 0) {
            skinInput = controller.active_account_name
            controller.load_account_skin_and_capes(controller.active_account_id)
        }
    }

    // Cuerpo 2 columnas al mismo nivel vertical exacto
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 20

        // COLUMNA IZQUIERDA: Cuentas Registradas + Métodos Login
        ColumnLayout {
            Layout.preferredWidth: 270
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignTop
            spacing: 12

            Text {
                text: (root.theme ? root.theme.tr("acc_registered") : "CUENTAS REGISTRADAS") + " (" + root.accountsList.length + ")"
                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; spacing: 6
                model: root.accountsList
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: accItemCard
                    required property var modelData
                    width: ListView.view.width; height: 54; radius: 10
                    readonly property bool act: !!modelData.is_active
                    color: act ? (root.theme ? root.theme.accentSoft : "#2210b981") : (accRowHover.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                    border.width: 1
                    border.color: act ? (root.theme ? root.theme.accentBorder : "#6610b981") : (accRowHover.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.36) : "#44ffffff") : (root.theme ? root.theme.borderHairline : "#0fffffff"))
                    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                    Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                    PointerGlow {
                        theme: root.theme; cornerRadius: 10; glowRadius: 96; maxOpacity: 0.22
                        activeOverride: accRowHover.containsMouse
                        manualX: accRowHover.containsMouse ? accRowHover.mouseX : -1
                        manualY: accRowHover.containsMouse ? accRowHover.mouseY : -1
                    }
                    MouseArea { id: accRowHover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 9
                        PlayerHead {
                            Layout.preferredWidth: 32; Layout.preferredHeight: 32
                            username: modelData.username || ""
                            skinUrl: (modelData.is_active && root.controller) ? root.controller.active_account_skin : (modelData.skin_url || "")
                            theme: root.theme
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Text { Layout.fillWidth: true; text: modelData.username || ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                Rectangle {
                                    visible: accItemCard.act
                                    Layout.preferredHeight: 16
                                    Layout.preferredWidth: activeAccTxt.implicitWidth + 10
                                    radius: 4
                                    color: root.theme ? root.theme.accentSoft : "#2210b981"
                                    border.width: 1; border.color: root.theme ? root.theme.accentBorder : "#5510b981"
                                    Text { id: activeAccTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("acc_active_badge") : ""; color: root.theme ? root.theme.accentHover : "#6ee7b7"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 8; font.weight: Font.Bold }
                                }
                            }
                            Text { Layout.fillWidth: true; text: (modelData.account_type || "Offline"); color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; elide: Text.ElideRight }
                        }
                        GhostButton {
                            visible: modelData.account_type !== "Offline"
                            theme: root.theme; compact: true; buttonHeight: 26; cornerRadius: 7; iconName: "refresh"; pixelSize: 11
                            tooltipText: root.theme ? root.theme.tr("reload_session") : ""
                            onClicked: if (root.controller) root.controller.refresh_account_session(modelData.id)
                        }
                        GhostButton {
                            visible: !accItemCard.act
                            theme: root.theme; compact: true; buttonHeight: 26; cornerRadius: 7; iconName: "check"; pixelSize: 11
                            onClicked: if (root.controller) root.controller.set_active_account(modelData.id)
                        }
                        GhostButton {
                            theme: root.theme; variant: "danger"; compact: true; buttonHeight: 26; cornerRadius: 7; iconName: "trash"; pixelSize: 11
                            onClicked: if (root.controller) root.controller.remove_account(modelData.id)
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

            // Tabs Auth [Minecraft | Ely.by | Offline]
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 9
                color: root.theme ? root.theme.bgCard : "#171b23"; border.width: 1; border.color: "#12ffffff"
                RowLayout {
                    anchors.fill: parent; anchors.margins: 3; spacing: 3
                    Repeater {
                        model: [{ id: "microsoft", label: "Minecraft" }, { id: "elyby", label: "Ely.by" }, { id: "offline", label: "Offline" }]
                        delegate: Rectangle {
                            id: authTabBtn
                            required property var modelData
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 7
                            readonly property bool sel: root.authTab === modelData.id
                            color: sel ? (root.theme ? root.theme.accent : "#10b981") : (authArea.containsMouse ? "#12ffffff" : "transparent")
                            scale: authArea.pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                            Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                            PointerGlow {
                                theme: root.theme; enabledGlow: !authTabBtn.sel; cornerRadius: 7; glowRadius: 56; maxOpacity: 0.22
                                activeOverride: authArea.containsMouse; manualX: authArea.containsMouse ? authArea.mouseX : -1; manualY: authArea.containsMouse ? authArea.mouseY : -1
                            }
                            Text { anchors.centerIn: parent; text: modelData.label; color: parent.sel ? (root.theme ? root.theme.accentFg : "#ffffff") : (authArea.containsMouse ? "#f4f6f9" : "#d1d5db"); font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea { id: authArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.authTab = modelData.id }
                        }
                    }
                }
            }

            // Contenedor de altura fija (priorizando Ely.by) para evitar saltos al cambiar método de login
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: (root.authTab === "microsoft" && (root.showManualMsa || root.deviceCode !== null))
                    ? Math.max(elyAuthPanel.implicitHeight, msaAuthPanel.implicitHeight)
                    : elyAuthPanel.implicitHeight

                // Panel Microsoft OAuth
                ColumnLayout {
                    id: msaAuthPanel
                    visible: root.authTab === "microsoft"
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8
                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("acc_msa_official") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap }

                    Rectangle {
                        visible: root.deviceCode !== null
                        Layout.fillWidth: true; Layout.preferredHeight: dcCol.implicitHeight + 16; radius: 10
                        color: root.theme ? root.theme.accentSoft : "#2210b981"; border.width: 1; border.color: root.theme ? root.theme.accentBorder : "#5510b981"
                        ColumnLayout {
                            id: dcCol; anchors.fill: parent; anchors.margins: 10; spacing: 6
                            Text { Layout.fillWidth: true; text: root.theme ? root.theme.trFmt("acc_msa_code_fmt", root.deviceCode ? root.deviceCode.user_code : "") : ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.weight: Font.Bold }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                GhostButton { theme: root.theme; variant: "accent_subtle"; buttonHeight: 28; fillWidth: true; text: root.theme ? root.theme.tr("acc_msa_open_link") : ""; onClicked: if (root.controller && root.deviceCode) root.controller.open_external_url(root.deviceCode.verification_uri) }
                                GhostButton { theme: root.theme; buttonHeight: 28; text: root.theme ? root.theme.tr("cancel") : ""; onClicked: if (root.controller) root.controller.cancel_microsoft_oauth() }
                            }
                        }
                    }

                    GhostButton {
                        visible: root.deviceCode === null
                        theme: root.theme
                        variant: "accent_subtle"
                        fillWidth: true
                        buttonHeight: 38
                        cornerRadius: 10
                        iconName: (root.controller && root.controller.is_busy_account) ? "loader" : "shield"
                        spinning: !!(root.controller && root.controller.is_busy_account)
                        enabledButton: !(root.controller && root.controller.is_busy_account)
                        text: (root.controller && root.controller.is_busy_account) ? (root.theme ? root.theme.tr("acc_msa_waiting") : "") : (root.theme ? root.theme.tr("acc_msa_btn") : "")
                        onClicked: if (root.controller) root.controller.start_microsoft_oauth()
                    }

                    Text {
                        visible: root.deviceCode === null
                        text: root.theme ? root.theme.tr("acc_manual_show") : ""
                        color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.underline: true
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showManualMsa = !root.showManualMsa }
                    }
                    RowLayout {
                        visible: root.showManualMsa && root.deviceCode === null
                        Layout.fillWidth: true; spacing: 6
                        GlassInput { Layout.fillWidth: true; boxHeight: 32; theme: root.theme; placeholderText: root.theme ? root.theme.tr("acc_manual_ph") : ""; text: root.msaIdentifier; onEdited: function(v) { root.msaIdentifier = v }; onAccepted: if (root.controller && root.msaIdentifier.trim().length > 0) root.controller.login_microsoft_direct(root.msaIdentifier) }
                        GhostButton { theme: root.theme; variant: "accent_subtle"; buttonHeight: 32; text: root.theme ? root.theme.tr("acc_link_btn") : ""; onClicked: if (root.controller && root.msaIdentifier.trim().length > 0) root.controller.login_microsoft_direct(root.msaIdentifier) }
                    }
                }

                // Panel Ely.by (define el tamaño fijo de referencia)
                ColumnLayout {
                    id: elyAuthPanel
                    visible: root.authTab === "elyby"
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 6
                    GlassInput { Layout.fillWidth: true; boxHeight: 34; theme: root.theme; placeholderText: root.theme ? root.theme.tr("acc_ely_user_ph") : ""; text: root.elyUser; onEdited: function(v) { root.elyUser = v } }
                    GlassInput { Layout.fillWidth: true; boxHeight: 34; theme: root.theme; echoMode: TextInput.Password; placeholderText: root.theme ? root.theme.tr("acc_ely_pass_ph") : ""; text: root.elyPass; onEdited: function(v) { root.elyPass = v }; onAccepted: if (root.controller && root.elyUser.trim().length > 0 && root.elyPass.length > 0) root.controller.login_elyby(root.elyUser, root.elyPass, root.elyTotp) }
                    GlassInput { Layout.fillWidth: true; boxHeight: 34; theme: root.theme; placeholderText: root.theme ? root.theme.tr("acc_ely_2fa_ph") : ""; text: root.elyTotp; onEdited: function(v) { root.elyTotp = v }; onAccepted: if (root.controller && root.elyUser.trim().length > 0 && root.elyPass.length > 0) root.controller.login_elyby(root.elyUser, root.elyPass, root.elyTotp) }
                    GhostButton { theme: root.theme; variant: "accent_subtle"; fillWidth: true; buttonHeight: 34; text: root.theme ? root.theme.tr("acc_ely_connect") : ""; onClicked: if (root.controller && root.elyUser.trim().length > 0 && root.elyPass.length > 0) root.controller.login_elyby(root.elyUser, root.elyPass, root.elyTotp) }
                }

                // Panel Offline
                ColumnLayout {
                    visible: root.authTab === "offline"
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8
                    Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("acc_offline_note") : "Perfil Local Offline"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        GlassInput { Layout.fillWidth: true; boxHeight: 36; theme: root.theme; placeholderText: root.theme ? root.theme.tr("acc_offline_ph") : ""; text: root.offlineName; onEdited: function(v) { root.offlineName = v }; onAccepted: if (root.controller && root.offlineName.trim().length > 0) { root.controller.add_offline_account(root.offlineName.trim()); root.offlineName = "" } }
                        GhostButton { theme: root.theme; variant: "accent_subtle"; buttonHeight: 36; text: root.theme ? root.theme.tr("acc_add_btn") : ""; onClicked: if (root.controller && root.offlineName.trim().length > 0) { root.controller.add_offline_account(root.offlineName.trim()); root.offlineName = "" } }
                    }
                }
            }
        }

        // Divisor vertical sutil
        Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

        // COLUMNA DERECHA: Estudio de Skin 3D + Capas (al mismo nivel superior!)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignTop
            spacing: 14
            readonly property bool hasActiveAccount: !!(root.controller && root.controller.active_account_id && root.controller.active_account_id.length > 0)

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Icon { Layout.preferredWidth: 14; Layout.preferredHeight: 14; name: "shirt"; color: root.theme ? root.theme.accent : "#10b981" }
                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    elide: Text.ElideRight
                    text: parent.parent.hasActiveAccount
                        ? (root.theme ? root.theme.trFmt("acc_skin_studio_fmt", root.controller.active_account_name) : "")
                        : (root.theme ? root.theme.tr("acc_skin_studio") : "ESTUDIO DE SKIN")
                    color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold
                }
            }

            Rectangle {
                visible: !parent.hasActiveAccount
                Layout.fillWidth: true
                Layout.preferredHeight: noAccRow.implicitHeight + 18
                radius: 10
                color: "#1cf59e0b"
                border.width: 1
                border.color: "#55f59e0b"

                RowLayout {
                    id: noAccRow
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 10
                    Icon { Layout.preferredWidth: 16; Layout.preferredHeight: 16; size: 16; name: "alert"; color: "#fbbf24" }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: root.theme ? root.theme.tr("acc_skin_need_account") : "Añade o inicia sesión en una cuenta a la izquierda para personalizar tu skin y capas."
                        color: "#fde68a"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 11
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                readonly property bool hasActiveAccount: parent.hasActiveAccount

                // Visor 3D limpio (Steve por defecto cuando no hay skin)
                Rectangle {
                    Layout.preferredWidth: 168
                    Layout.preferredHeight: 215
                    radius: 12
                    color: root.theme ? root.theme.bgVoid : "#0c0e12"
                    border.width: 1; border.color: root.theme ? root.theme.borderHairline : "#14ffffff"
                    SkinViewer3D {
                        anchors.fill: parent
                        anchors.margins: 4
                        theme: root.theme
                        skinUrl: root.controller ? root.controller.active_account_skin : ""
                        capeUrl: root.activeCapeUrl
                        slim: root.controller ? (root.controller.active_account_model === "slim") : false
                    }
                }

                // Controles Geometría + Archivo Local + Nick/URL
                ColumnLayout {
                    Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: 10

                    Text { text: root.theme ? root.theme.tr("acc_arm_geometry") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                    SegmentedControl {
                        Layout.fillWidth: true
                        fillWidth: true
                        controlHeight: 34
                        theme: root.theme
                        enabled: parent.parent.hasActiveAccount
                        opacity: parent.parent.hasActiveAccount ? 1.0 : 0.5
                        currentValue: root.controller ? root.controller.active_account_model : "classic"
                        options: [
                            { id: "classic", label: root.theme ? root.theme.tr("acc_classic_4px") : "" },
                            { id: "slim",    label: root.theme ? root.theme.tr("acc_slim_3px") : "" }
                        ]
                        onSelected: function(val) {
                            if (root.controller && root.controller.active_account_id.length > 0) {
                                root.controller.update_account_skin(root.controller.active_account_id, root.controller.active_account_skin, val)
                            }
                        }
                    }

                    Text { text: root.theme ? root.theme.tr("acc_local_file") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        GhostButton { theme: root.theme; fillWidth: true; buttonHeight: 34; iconName: "upload"; enabledButton: parent.parent.parent.hasActiveAccount; text: root.theme ? root.theme.tr("acc_upload_skin") : ""; onClicked: root.requestSkinPicker() }
                        GhostButton {
                            theme: root.theme; compact: true; buttonHeight: 34; iconName: "refresh"
                            enabledButton: parent.parent.parent.hasActiveAccount
                            tooltipText: root.theme ? root.theme.tr("acc_restore_skin_tip") : ""
                            onClicked: if (root.controller && root.controller.active_account_id.length > 0) root.controller.update_account_skin(root.controller.active_account_id, root.controller.active_account_name, root.controller.active_account_model)
                        }
                    }

                    Text { text: root.theme ? root.theme.tr("acc_import_nick") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        GlassInput { Layout.fillWidth: true; boxHeight: 36; theme: root.theme; enabled: parent.parent.parent.hasActiveAccount; opacity: parent.parent.parent.hasActiveAccount ? 1.0 : 0.5; placeholderText: root.theme ? root.theme.tr("acc_import_ph") : ""; text: root.skinInput; onEdited: function(v) { root.skinInput = v } }
                        GhostButton {
                            theme: root.theme; variant: "accent_subtle"; buttonHeight: 36; enabledButton: parent.parent.parent.hasActiveAccount; text: root.theme ? root.theme.tr("acc_apply") : ""
                            onClicked: if (root.controller && root.controller.active_account_id.length > 0) root.controller.update_account_skin(root.controller.active_account_id, root.skinInput, root.controller.active_account_model)
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: root.theme ? root.theme.tr("acc_capes") : ""; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                GhostButton {
                    visible: root.activeCapeUrl.length > 0
                    theme: root.theme; variant: "ghost"; buttonHeight: 26; cornerRadius: 7; iconName: "close"; pixelSize: 10; horizontalPadding: 10; text: root.theme ? root.theme.tr("acc_remove_cape") : ""
                    onClicked: if (root.controller) root.controller.set_account_cape(root.controller.active_account_id, "")
                }
            }

            Text {
                visible: root.capesList.length === 0
                Layout.fillWidth: true
                text: (root.controller && root.controller.active_account_type !== "Microsoft")
                    ? (root.theme ? root.theme.tr("acc_capes_non_msa") : "")
                    : (root.theme ? root.theme.tr("acc_capes_empty") : "")
                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap
            }

            GridView {
                visible: root.capesList.length > 0
                Layout.fillWidth: true; Layout.fillHeight: true
                cellWidth: Math.floor((width - 8) / 3); cellHeight: 92
                clip: true
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                model: root.capesList
                delegate: Item {
                    required property var modelData
                    width: GridView.view.cellWidth; height: 90
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 4; radius: 10
                        color: modelData.active ? (root.theme ? root.theme.accentSoft : "#2210b981") : (capeArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23"))
                        border.width: modelData.active ? 1.5 : 1
                        border.color: modelData.active ? (root.theme ? root.theme.accent : "#10b981") : (capeArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#44ffffff") : "#12ffffff")
                        scale: capeArea.pressed ? 0.97 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                        Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                        Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }

                        PointerGlow {
                            theme: root.theme; cornerRadius: 10; glowRadius: 78; maxOpacity: 0.24
                            activeOverride: capeArea.containsMouse; manualX: capeArea.containsMouse ? capeArea.mouseX : -1; manualY: capeArea.containsMouse ? capeArea.mouseY : -1
                        }

                        ColumnLayout {
                            anchors.centerIn: parent; width: parent.width - 14; spacing: 5
                            // Recorte UV exacto de la cara frontal de la capa (1,1,10,16 sobre textura 64x32) para nitidez pixel-art grande
                            Canvas {
                                id: capeFrontCanvas
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 50
                                antialiasing: false
                                smooth: false
                                readonly property string safeUrl: {
                                    var u = modelData.url || ""
                                    return u.indexOf("http://") === 0 ? ("https://" + u.substring(7)) : u
                                }
                                Component.onCompleted: if (safeUrl.length > 0) loadImage(safeUrl)
                                onSafeUrlChanged: if (safeUrl.length > 0) loadImage(safeUrl)
                                onImageLoaded: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.reset()
                                    ctx.imageSmoothingEnabled = false
                                    if (safeUrl.length > 0 && isImageLoaded(safeUrl)) {
                                        ctx.drawImage(safeUrl, 1, 1, 10, 16, 0, 0, width, height)
                                    } else {
                                        ctx.fillStyle = "#1f2937"
                                        ctx.fillRect(0, 0, width, height)
                                    }
                                }
                            }
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                                text: modelData.alias || ""; color: "#e2e7ef"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: modelData.active ? Font.Bold : Font.Medium; elide: Text.ElideRight
                            }
                        }
                        MouseArea { id: capeArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.controller) root.controller.set_account_cape(root.controller.active_account_id, modelData.id) }
                    }
                }
            }

            Item {
                visible: root.capesList.length === 0
                Layout.fillHeight: true
            }
        }
    }
}
