import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "atoms"

ModalShell {
    id: root
    property var controller

    modalWidth: 840
    modalHeight: 610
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

    FileDialog {
        id: localSkinDialog
        title: "Seleccionar skin (.png 64x64)"
        nameFilters: ["Imagen PNG (*.png)"]
        onAccepted: if (root.controller && root.controller.active_account_id.length > 0) {
            root.controller.upload_local_skin_file(root.controller.active_account_id, selectedFile.toString(), root.controller.active_account_model)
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
                            Text { Layout.fillWidth: true; text: modelData.username || ""; color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight }
                            Text { Layout.fillWidth: true; text: (modelData.account_type || "Offline"); color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; elide: Text.ElideRight }
                        }
                        GhostButton {
                            visible: modelData.account_type !== "Offline"
                            theme: root.theme; compact: true; buttonHeight: 26; cornerRadius: 7; iconName: "refresh"; pixelSize: 11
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

            // Panel Microsoft OAuth (sin overflow en botón esperando autorización)
            ColumnLayout {
                visible: root.authTab === "microsoft"
                Layout.fillWidth: true; spacing: 8
                Text { Layout.fillWidth: true; text: "Autenticación Oficial Microsoft OAuth 2.0"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap }

                Rectangle {
                    visible: root.deviceCode !== null
                    Layout.fillWidth: true; Layout.preferredHeight: dcCol.implicitHeight + 16; radius: 10
                    color: root.theme ? root.theme.accentSoft : "#2210b981"; border.width: 1; border.color: root.theme ? root.theme.accentBorder : "#5510b981"
                    ColumnLayout {
                        id: dcCol; anchors.fill: parent; anchors.margins: 10; spacing: 6
                        Text { Layout.fillWidth: true; text: "Código: " + (root.deviceCode ? root.deviceCode.user_code : ""); color: "#f4f6f9"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 14; font.weight: Font.Bold }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            GhostButton { theme: root.theme; variant: "primary"; buttonHeight: 28; fillWidth: true; text: "Abrir enlace"; onClicked: if (root.controller && root.deviceCode) root.controller.open_external_url(root.deviceCode.verification_uri) }
                            GhostButton { theme: root.theme; buttonHeight: 28; text: "Cancelar"; onClicked: if (root.controller) root.controller.cancel_microsoft_oauth() }
                        }
                    }
                }

                Rectangle {
                    visible: root.deviceCode === null
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(40, msaRow.implicitHeight + 16)
                    radius: 10
                    color: msaArea.containsMouse ? (root.theme ? root.theme.bgElevated : "#1d222c") : (root.theme ? root.theme.bgCard : "#171b23")
                    border.width: 1
                    border.color: msaArea.containsMouse ? (root.theme ? root.theme.rgba(root.theme.accent, 0.42) : "#5510b981") : (root.theme ? root.theme.borderStrong : "#1fffffff")
                    scale: msaArea.pressed ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: root.theme ? root.theme.durPress : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: root.theme ? root.theme.easeOut : [0.23, 1.0, 0.32, 1.0] } }
                    Behavior on color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                    Behavior on border.color { ColorAnimation { duration: root.theme ? root.theme.durFast : 140 } }
                    PointerGlow {
                        theme: root.theme; cornerRadius: 10; glowRadius: 96; maxOpacity: 0.24
                        activeOverride: msaArea.containsMouse; manualX: msaArea.containsMouse ? msaArea.mouseX : -1; manualY: msaArea.containsMouse ? msaArea.mouseY : -1
                    }
                    RowLayout {
                        id: msaRow; anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                        Icon { Layout.preferredWidth: 15; Layout.preferredHeight: 15; name: "shield"; color: root.theme ? root.theme.accent : "#10b981" }
                        Text {
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            text: (root.controller && root.controller.is_busy_account) ? "Esperando autorización en el navegador..." : "Iniciar Sesión con Microsoft"
                            color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                        }
                    }
                    MouseArea { id: msaArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.controller) root.controller.start_microsoft_oauth() }
                }

                Text {
                    visible: root.deviceCode === null
                    text: "¿Vincular por Gamertag o Token directo?"
                    color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.underline: true
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showManualMsa = !root.showManualMsa }
                }
                RowLayout {
                    visible: root.showManualMsa && root.deviceCode === null
                    Layout.fillWidth: true; spacing: 6
                    GlassInput { Layout.fillWidth: true; boxHeight: 32; theme: root.theme; placeholderText: "Token o Gamertag"; text: root.msaIdentifier; onEdited: function(v) { root.msaIdentifier = v } }
                    GhostButton { theme: root.theme; variant: "primary"; buttonHeight: 32; text: "Vincular"; onClicked: if (root.controller) root.controller.login_microsoft_direct(root.msaIdentifier) }
                }
            }

            // Panel Ely.by
            ColumnLayout {
                visible: root.authTab === "elyby"; Layout.fillWidth: true; spacing: 6
                GlassInput { Layout.fillWidth: true; boxHeight: 34; theme: root.theme; placeholderText: "Usuario o correo Ely.by"; text: root.elyUser; onEdited: function(v) { root.elyUser = v } }
                GlassInput { Layout.fillWidth: true; boxHeight: 34; theme: root.theme; echoMode: TextInput.Password; placeholderText: "Contraseña"; text: root.elyPass; onEdited: function(v) { root.elyPass = v } }
                GhostButton { theme: root.theme; variant: "primary"; fillWidth: true; buttonHeight: 34; text: "Entrar con Ely.by"; onClicked: if (root.controller) root.controller.login_elyby(root.elyUser, root.elyPass, root.elyTotp) }
            }

            // Panel Offline
            RowLayout {
                visible: root.authTab === "offline"; Layout.fillWidth: true; spacing: 6
                GlassInput { Layout.fillWidth: true; boxHeight: 36; theme: root.theme; placeholderText: "Nick Offline (ej. Steve)"; text: root.offlineName; onEdited: function(v) { root.offlineName = v } }
                GhostButton { theme: root.theme; variant: "primary"; buttonHeight: 36; text: "Añadir"; onClicked: if (root.controller && root.offlineName.trim().length > 0) { root.controller.add_offline_account(root.offlineName.trim()); root.offlineName = "" } }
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

            RowLayout {
                Layout.fillWidth: true
                Row {
                    Layout.fillWidth: true; spacing: 8
                    Icon { width: 14; height: 14; name: "shirt"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: "ESTUDIO DE SKIN: " + (root.controller ? root.controller.active_account_name : "GhostPlayer")
                        color: "#f4f6f9"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter
                    }
                }
                GhostButton {
                    visible: root.controller && root.controller.active_account_type !== "Offline"
                    theme: root.theme; buttonHeight: 28; cornerRadius: 8; iconName: "refresh"; pixelSize: 11; text: "Recargar Sesión"
                    onClicked: if (root.controller) root.controller.refresh_account_session(root.controller.active_account_id)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 16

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

                    Text { text: "GEOMETRÍA DE BRAZOS"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: [{ id: "classic", label: "Clásico" }, { id: "slim", label: "Slim" }]
                            delegate: PillFilter {
                                required property var modelData
                                theme: root.theme; label: modelData.label; pillHeight: 32
                                active: root.controller && root.controller.active_account_model === modelData.id
                                onClicked: if (root.controller && root.controller.active_account_id.length > 0) root.controller.update_account_skin(root.controller.active_account_id, root.controller.active_account_skin, modelData.id)
                            }
                        }
                    }

                    Text { text: "ARCHIVO LOCAL (.PNG 64×64)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        GhostButton { theme: root.theme; fillWidth: true; buttonHeight: 34; iconName: "upload"; text: "Subir Skin (.png)"; onClicked: localSkinDialog.open() }
                        GhostButton {
                            theme: root.theme; compact: true; buttonHeight: 34; iconName: "refresh"
                            onClicked: if (root.controller && root.controller.active_account_id.length > 0) root.controller.update_account_skin(root.controller.active_account_id, root.controller.active_account_name, root.controller.active_account_model)
                        }
                    }

                    Text { text: "IMPORTAR POR NICK PREMIUM O URL"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        GlassInput { Layout.fillWidth: true; boxHeight: 36; theme: root.theme; placeholderText: "Nick o https://..."; text: root.skinInput; onEdited: function(v) { root.skinInput = v } }
                        GhostButton {
                            theme: root.theme; variant: "primary"; buttonHeight: 36; text: "Aplicar"
                            onClicked: if (root.controller && root.controller.active_account_id.length > 0) root.controller.update_account_skin(root.controller.active_account_id, root.skinInput, root.controller.active_account_model)
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.theme ? root.theme.borderHairline : "#0fffffff" }

            RowLayout {
                Layout.fillWidth: true
                Text { Layout.fillWidth: true; text: "CAPAS DE LA CUENTA"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.weight: Font.Bold }
                GhostButton {
                    visible: root.activeCapeUrl.length > 0
                    theme: root.theme; buttonHeight: 26; pixelSize: 10; text: "Quitar capa"
                    onClicked: if (root.controller) root.controller.set_account_cape(root.controller.active_account_id, "")
                }
            }

            Text {
                visible: root.capesList.length === 0
                Layout.fillWidth: true
                text: (root.controller && root.controller.active_account_type !== "Microsoft")
                    ? "Solo disponible para cuentas Microsoft. Ely.by gestiona sus capas en su web."
                    : "Esta cuenta no tiene capas activas."
                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap
            }

            GridView {
                visible: root.capesList.length > 0
                Layout.fillWidth: true; Layout.fillHeight: true
                cellWidth: Math.floor(width / 3); cellHeight: 96
                clip: true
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
