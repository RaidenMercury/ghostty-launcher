import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Item {
    id: root
    property var theme
    property var controller
    property bool isOpen: false

    anchors.fill: parent
    z: 110

    property string authTab: "microsoft" // "microsoft" | "elyby" | "offline"
    property bool showManualMsa: false
    property string msaIdentifier: ""
    property string elyUser: ""
    property string elyPass: ""
    property string elyTotp: ""
    property string offlineName: ""
    property string skinInput: ""

    readonly property var accountsList: {
        try {
            return JSON.parse(controller ? controller.accounts_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var capesList: {
        try {
            return JSON.parse(controller ? controller.capes_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var deviceCode: {
        try {
            var raw = controller ? controller.device_code_json : ""
            return raw.length > 2 ? JSON.parse(raw) : null
        } catch (e) {
            return null
        }
    }

    readonly property string activeCapeUrl: {
        for (var i = 0; i < capesList.length; i++) {
            if (capesList[i].active) return capesList[i].url || ""
        }
        return ""
    }

    onVisibleChanged: {
        if (visible && controller && controller.active_account_id.length > 0) {
            skinInput = controller.active_account_name
            controller.load_account_skin_and_capes(controller.active_account_id)
        }
    }

    FileDialog {
        id: skinPngDialog
        title: "Seleccionar archivo Skin (.png 64x64)"
        nameFilters: ["PNG Skin (*.png)"]
        onAccepted: {
            if (root.controller) {
                root.controller.upload_local_skin_file(
                    root.controller.active_account_id,
                    selectedFile.toString(),
                    root.controller.active_account_model
                )
            }
        }
    }

    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

    Rectangle {
        anchors.fill: parent
        color: "#b806080c"
        MouseArea {
            anchors.fill: parent
            onClicked: root.isOpen = false
        }
    }

    Item {
        id: accModalFrame
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 860)
        height: Math.min(parent.height - 36, 600)
        scale: root.isOpen ? 1.0 : 0.965
        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

        SoftGlow {
            anchors.fill: parent
            shadowOnly: true
            radius: 20
            shadowBlur: 0.9
            shadowColor: "#e6000000"
            shadowOffsetY: 14
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#29ffffff"
            clip: true

            // Swallow clicks inside the modal body so misclicks on empty space NEVER close it
            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.leftMargin: 32; anchors.rightMargin: 32; height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#3dffffff" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 18

            // Header: ADMINISTRACIÓN DE CUENTAS
            RowLayout {
                Layout.fillWidth: true
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: root.theme ? root.theme.tr("acc_title") : "ADMINISTRACIÓN DE CUENTAS"
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 22
                        font.bold: true
                    }
                    Text {
                        text: root.theme ? root.theme.tr("acc_sub") : "Gestiona tus cuentas, skins y capas desde un solo lugar"
                        color: "#9ca3af"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                    }
                }

                Rectangle {
                    width: 34; height: 34; radius: 10
                    color: closeArea.containsMouse ? "#1affffff" : "#0bffffff"
                    border.width: 1
                    border.color: "#1fffffff"
                    Icon { anchors.centerIn: parent; width: 14; height: 14; name: "x"; color: "#d1d5db" }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.isOpen = false
                    }
                }
            }

            // Main 2-column content
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 24

                // LEFT COLUMN: Registered Accounts + Auth Tabs
                ColumnLayout {
                    Layout.minimumWidth: 280
                    Layout.preferredWidth: 280
                    Layout.maximumWidth: 280
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

                    // Exact header bar matching RIGHT COLUMN ESTUDIO DE SKIN height without clipping larger fonts
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: 28
                        Layout.preferredHeight: Math.max(28, implicitHeight)
                        Row {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 6
                            Icon { width: 14; height: 14; name: "user"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: (root.theme ? root.theme.tr("acc_registered") : "CUENTAS REGISTRADAS") + " (" + root.accountsList.length + ")"
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    // Accounts List
                    ListView {
                        id: accListView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 8
                        model: root.accountsList

                        delegate: Rectangle {
                            width: accListView.width
                            height: 54
                            radius: 12
                            color: modelData.is_active ? "#12ffffff" : "#08ffffff"
                            border.width: 1
                            border.color: modelData.is_active
                                ? (root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#10b981")
                                : "#1fffffff"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                PlayerHead {
                                    Layout.preferredWidth: 32
                                    Layout.preferredHeight: 32
                                    width: 32; height: 32
                                    username: modelData.username || "Player"
                                    uuid: modelData.uuid || ""
                                    skinUrl: (modelData.is_active && root.controller) ? root.controller.active_account_skin : (modelData.skin_url || "")
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.username || "Player"
                                            color: "#f3f4f6"
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Rectangle {
                                            Layout.preferredHeight: 16
                                            Layout.preferredWidth: badgeT.implicitWidth + 10
                                            radius: 8
                                            color: "#1affffff"
                                            border.width: 1
                                            border.color: "#29ffffff"
                                            Text {
                                                id: badgeT
                                                anchors.centerIn: parent
                                                text: modelData.account_type === "Microsoft" ? "MSA" :
                                                      (modelData.account_type === "ElyBy" ? "ELY.BY" : "OFF")
                                                color: "#e5e7eb"
                                                font.pixelSize: 8
                                                font.bold: true
                                            }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: ((modelData.skin_model || "classic") === "slim" ? "Slim" : "Clásico") + " · " + (modelData.uuid || "").substring(0, 7)
                                        color: "#9ca3af"
                                        font.family: (typeof theme !== "undefined" && theme) ? theme.monoFont : (root.theme ? root.theme.monoFont : "Monospace")
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                // Refresh session icon button
                                MouseArea {
                                    visible: modelData.account_type !== "Offline"
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    width: 22; height: 22
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.refresh_account_session(modelData.id)
                                    Icon { anchors.centerIn: parent; width: 12; height: 12; name: "refresh"; color: "#9ca3af" }
                                }

                                // Select / Active Checkmark button
                                Rectangle {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    width: 22; height: 22; radius: 11
                                    color: modelData.is_active ? (root.theme ? root.theme.accent : "#10b981") : "#14ffffff"
                                    Icon {
                                        anchors.centerIn: parent
                                        width: 11; height: 11; name: "check"
                                        color: modelData.is_active ? "#ffffff" : "#9ca3af"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.controller) root.controller.set_active_account(modelData.id)
                                    }
                                }

                                // Delete account button
                                MouseArea {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    width: 22; height: 22
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.remove_account(modelData.id)
                                    Icon { anchors.centerIn: parent; width: 12; height: 12; name: "trash"; color: "#9ca3af" }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; height: 1; color: "#1affffff" }

                    // 3 Auth Tabs: Minecraft | Ely.by | Offline
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        height: 36
                        radius: 10
                        color: "#0bffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 4
                            spacing: 4

                            Repeater {
                                model: [
                                    { id: "microsoft", label: "Minecraft" },
                                    { id: "elyby", label: "Ely.by" },
                                    { id: "offline", label: "Offline" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 7
                                    readonly property bool active: root.authTab === modelData.id
                                    color: active ? (root.theme ? root.theme.accent : "#10b981") : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: parent.active ? "#ffffff" : "#9ca3af"
                                        font.pixelSize: 11
                                        font.bold: parent.active
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.authTab = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Auth Tab Body
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 136

                        // Tab 1: Microsoft OAuth 2.0
                        ColumnLayout {
                            visible: root.authTab === "microsoft"
                            anchors.fill: parent
                            spacing: 8

                            Text {
                                text: root.theme ? root.theme.tr("acc_msa_official") : "Autenticación Oficial Microsoft OAuth 2.0"
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                            }

                            // Device Code box if active
                            Rectangle {
                                visible: root.deviceCode !== null
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.max(88, codeCol.implicitHeight + 18)
                                height: Math.max(88, codeCol.implicitHeight + 18)
                                radius: 10
                                clip: true
                                color: "#40000000"
                                border.width: 1
                                border.color: root.theme ? root.theme.accent : "#10b981"

                                ColumnLayout {
                                    id: codeCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 9
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: root.theme ? root.theme.tr("acc_msa_code_prompt") : "Introduce este código en microsoft.com/link:"
                                            color: "#d1d5db"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 10
                                            wrapMode: Text.WordWrap
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignTop
                                            text: root.theme ? root.theme.tr("acc_msa_open_link") : "Abrir enlace"
                                            color: root.theme ? root.theme.accent : "#10b981"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 10
                                            font.bold: true
                                            font.underline: true
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.controller && root.deviceCode) root.controller.open_external_url(root.deviceCode.verification_uri)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.deviceCode ? root.deviceCode.user_code : ""
                                        color: root.theme ? root.theme.accent : "#10b981"
                                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                                        font.pixelSize: 18
                                        font.bold: true
                                        font.letterSpacing: 3
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: root.theme ? root.theme.tr("acc_msa_waiting") : "Esperando autorización en el navegador..."
                                            color: "#9ca3af"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: root.theme ? root.theme.tr("cancel") : "Cancelar"
                                            color: "#f87171"
                                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                            font.pixelSize: 10
                                            font.bold: true
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.controller) root.controller.cancel_microsoft_oauth()
                                            }
                                        }
                                    }
                                }
                            }

                            // Official 4-square Microsoft Login Button (bounded width + wrapping/elide so long waiting text NEVER overflows!)
                            Rectangle {
                                visible: root.deviceCode === null
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.max(40, msaBtnRow.implicitHeight + 16)
                                height: Math.max(40, msaBtnRow.implicitHeight + 16)
                                radius: 10
                                clip: true
                                color: msaArea.containsMouse ? "#1fffffff" : "#12ffffff"
                                border.width: 1
                                border.color: "#29ffffff"

                                RowLayout {
                                    id: msaBtnRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 10

                                    Grid {
                                        columns: 2
                                        spacing: 1.5
                                        Layout.alignment: Qt.AlignVCenter
                                        Rectangle { width: 7; height: 7; color: "#f25022" }
                                        Rectangle { width: 7; height: 7; color: "#7fba00" }
                                        Rectangle { width: 7; height: 7; color: "#00a4ef" }
                                        Rectangle { width: 7; height: 7; color: "#ffb900" }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.alignment: Qt.AlignVCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        text: (root.controller && root.controller.is_busy_account)
                                            ? (root.theme ? root.theme.tr("acc_msa_waiting") : "Solicitando código...")
                                            : (root.theme ? root.theme.tr("acc_msa_btn") : "Iniciar Sesión con Microsoft")
                                        color: "#f3f4f6"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 12
                                        font.bold: true
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: msaArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.start_microsoft_oauth()
                                }
                            }

                            Text {
                                visible: root.deviceCode === null
                                text: root.showManualMsa
                                    ? (root.theme ? root.theme.tr("acc_manual_hide") : "Ocultar vinculación manual")
                                    : (root.theme ? root.theme.tr("acc_manual_show") : "¿Vincular por Gamertag o Token directo?")
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                                font.underline: true
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.showManualMsa = !root.showManualMsa
                                }
                            }

                            RowLayout {
                                visible: root.showManualMsa && root.deviceCode === null
                                Layout.fillWidth: true
                                spacing: 6
                                TextField {
                                    Layout.fillWidth: true
                                    text: root.msaIdentifier
                                    placeholderText: "Gamertag / MSA Token..."
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 11
                                    onTextChanged: root.msaIdentifier = text
                                    background: Rectangle { height: 30; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 30
                                    Layout.preferredWidth: Math.max(76, vincTxt.implicitWidth + 24)
                                    height: 30; width: Math.max(76, vincTxt.implicitWidth + 24); radius: 8
                                    color: root.theme ? root.theme.accent : "#10b981"
                                    Text { id: vincTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("acc_link_btn") : "Vincular"; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.controller) root.controller.login_microsoft_direct(root.msaIdentifier)
                                    }
                                }
                            }
                        }

                        // Tab 2: Ely.by
                        ColumnLayout {
                            visible: root.authTab === "elyby"
                            anchors.fill: parent
                            spacing: 6

                            TextField {
                                Layout.fillWidth: true
                                text: root.elyUser
                                placeholderText: root.theme ? root.theme.tr("acc_ely_user_ph") : "Usuario o Correo de Ely.by..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                onTextChanged: root.elyUser = text
                                background: Rectangle { height: 32; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                TextField {
                                    Layout.fillWidth: true
                                    text: root.elyPass
                                    echoMode: TextInput.Password
                                    placeholderText: root.theme ? root.theme.tr("acc_ely_pass_ph") : "Contraseña..."
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 11
                                    onTextChanged: root.elyPass = text
                                    background: Rectangle { height: 32; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                                TextField {
                                    Layout.preferredWidth: 80
                                    text: root.elyTotp
                                    placeholderText: root.theme ? root.theme.tr("acc_ely_2fa_ph") : "2FA (opc)"
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.monoFont : "Monospace"
                                    font.pixelSize: 11
                                    onTextChanged: root.elyTotp = text
                                    background: Rectangle { height: 32; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                height: 34
                                radius: 8
                                color: root.theme ? root.theme.accent : "#10b981"
                                Text { anchors.centerIn: parent; text: root.theme ? root.theme.tr("acc_ely_connect") : "Conectar con Ely.by"; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.login_elyby(root.elyUser, root.elyPass, root.elyTotp)
                                }
                            }
                        }

                        // Tab 3: Offline
                        ColumnLayout {
                            visible: root.authTab === "offline"
                            anchors.fill: parent
                            spacing: 8

                            Text {
                                text: root.theme ? root.theme.tr("acc_offline_note") : "Perfil Local Offline (UUID v3 Determinista)"
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                TextField {
                                    Layout.fillWidth: true
                                    text: root.offlineName
                                    placeholderText: root.theme ? root.theme.tr("acc_offline_ph") : "Nombre de jugador..."
                                    placeholderTextColor: "#6b7280"
                                    color: "#f3f4f6"
                                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                    font.pixelSize: 12
                                    onTextChanged: root.offlineName = text
                                    background: Rectangle { height: 36; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                }
                                Rectangle {
                                    Layout.preferredHeight: 36
                                    Layout.preferredWidth: Math.max(100, offCreateTxt.implicitWidth + 28)
                                    height: 36; width: Math.max(100, offCreateTxt.implicitWidth + 28); radius: 8
                                    color: root.theme ? root.theme.accent : "#10b981"
                                    Text { id: offCreateTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("acc_offline_create") : "+ Crear"; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.controller && root.offlineName.trim().length > 0) {
                                                root.controller.add_offline_account(root.offlineName)
                                                root.offlineName = ""
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // RIGHT COLUMN: 3D Skin & Cape Studio (aligned symmetrically to LEFT COLUMN header at Y=0)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 12

                    // Header: ESTUDIO DE SKIN + Recargar Sesión (matches Left header bar!)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: 28
                        Layout.preferredHeight: Math.max(28, implicitHeight)
                        Row {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 6
                            Icon { width: 14; height: 14; name: "shirt"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: (root.theme ? root.theme.tr("acc_skin_studio") : "ESTUDIO DE SKIN") + ": " + (root.controller ? root.controller.active_account_name : "GhostPlayer")
                                color: "#f3f4f6"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 11
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            visible: root.controller && root.controller.active_account_type !== "Offline"
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: relRow.implicitWidth + 18
                            Layout.alignment: Qt.AlignVCenter
                            height: 28
                            width: relRow.implicitWidth + 18
                            radius: 8
                            color: relArea.containsMouse ? "#1affffff" : "#0bffffff"
                            border.width: 1
                            border.color: "#1fffffff"
                            Row {
                                id: relRow
                                anchors.centerIn: parent
                                spacing: 6
                                Icon { width: 12; height: 12; name: "refresh"; color: "#d1d5db"; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: root.theme ? root.theme.tr("acc_reload_session") : "Recargar Sesión"; color: "#e5e7eb"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                id: relArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.controller) root.controller.refresh_account_session(root.controller.active_account_id)
                            }
                        }
                    }

                    // 3D Viewer + Controls Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        // 3D Skin Box with ambient bloom aura
                        Rectangle {
                            Layout.preferredWidth: 184
                            Layout.preferredHeight: 204
                            width: 184
                            height: 204
                            radius: 16
                            color: "#0bffffff"
                            border.width: 1
                            border.color: root.theme ? root.theme.rgba(root.theme.accent, 0.34) : "#2effffff"
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                radius: 16
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#2a10b981" }
                                    GradientStop { position: 0.85; color: "transparent" }
                                }
                            }

                            // Soft Gaussian bloom halo behind 3D avatar (no flat circle!)
                            SoftGlow {
                                anchors.centerIn: parent
                                width: 96
                                height: 112
                                radius: 48
                                blurMax: 42
                                blurAmount: 0.95
                                glowColor: root.theme ? root.theme.accent : "#10b981"
                                glowOpacity: 0.30
                            }

                            // Top specular glass highlight
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                height: 1
                                color: "#3dffffff"
                            }

                            SkinViewer3D {
                                anchors.centerIn: parent
                                theme: root.theme
                                skinUrl: root.controller ? root.controller.active_account_skin : ""
                                capeUrl: root.activeCapeUrl
                                slim: root.controller ? (root.controller.active_account_model === "slim") : false
                            }
                        }

                        // Right Controls: Arm Geometry, Upload PNG, Import by Nick/URL
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                Text { text: root.theme ? root.theme.tr("acc_arm_geometry") : "GEOMETRÍA DE BRAZOS"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Repeater {
                                        model: [
                                            { id: "classic", label: root.theme ? root.theme.tr("acc_classic_4px") : "Clásico (4px)" },
                                            { id: "slim", label: root.theme ? root.theme.tr("acc_slim_3px") : "Slim (3px)" }
                                        ]
                                        delegate: Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 34
                                            height: 34
                                            radius: 8
                                            readonly property bool active: root.controller && root.controller.active_account_model === modelData.id
                                            color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#2210b981") : "#0bffffff"
                                            border.width: 1
                                            border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: "#f3f4f6"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 11
                                                font.bold: parent.active
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (root.controller) {
                                                        root.controller.update_account_skin(
                                                            root.controller.active_account_id,
                                                            root.skinInput,
                                                            modelData.id
                                                        )
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                Text { text: root.theme ? root.theme.tr("acc_local_file") : "ARCHIVO LOCAL (.PNG 64×64)"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        height: 34
                                        radius: 8
                                        color: upArea.containsMouse ? "#1affffff" : "#0bffffff"
                                        border.width: 1
                                        border.color: "#1fffffff"

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            Icon { width: 13; height: 13; name: "upload"; color: root.theme ? root.theme.accent : "#10b981"; anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: root.theme ? root.theme.tr("acc_upload_skin") : "Subir Skin (.png)"; color: "#f3f4f6"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                        }

                                        MouseArea {
                                            id: upArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: skinPngDialog.open()
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 34
                                        Layout.preferredHeight: 34
                                        width: 34; height: 34; radius: 8
                                        color: "#0bffffff"
                                        border.width: 1
                                        border.color: "#1fffffff"
                                        Icon { anchors.centerIn: parent; width: 13; height: 13; name: "refresh"; color: "#d1d5db" }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.controller) {
                                                    root.controller.update_account_skin(
                                                        root.controller.active_account_id,
                                                        root.controller.active_account_name,
                                                        root.controller.active_account_model
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                Text { text: root.theme ? root.theme.tr("acc_import_nick") : "IMPORTAR POR NICK PREMIUM O URL"; color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10; font.bold: true }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    TextField {
                                        Layout.fillWidth: true
                                        text: root.skinInput
                                        placeholderText: root.theme ? root.theme.tr("acc_import_ph") : "ej. RaidenMercury, Technoblade o URL..."
                                        placeholderTextColor: "#6b7280"
                                        color: "#f3f4f6"
                                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                        font.pixelSize: 12
                                        onTextChanged: root.skinInput = text
                                        background: Rectangle { height: 34; radius: 8; color: "#0bffffff"; border.width: 1; border.color: "#1fffffff" }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 34
                                        Layout.preferredWidth: Math.max(84, applySkinTxt.implicitWidth + 28)
                                        height: 34
                                        width: Math.max(84, applySkinTxt.implicitWidth + 28)
                                        radius: 8
                                        clip: true
                                        color: applySkinArea.containsMouse ? (root.theme ? root.theme.accentHover : "#34d399") : (root.theme ? root.theme.accent : "#10b981")
                                        Rectangle {
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.leftMargin: 8; anchors.rightMargin: 8; height: 1; color: "#55ffffff"
                                        }
                                        Text { id: applySkinTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("acc_apply") : "Aplicar"; color: "#ffffff"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12; font.bold: true }
                                        MouseArea {
                                            id: applySkinArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.controller && root.skinInput.trim().length > 0) {
                                                    root.controller.update_account_skin(
                                                        root.controller.active_account_id,
                                                        root.skinInput,
                                                        root.controller.active_account_model
                                                    )
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; height: 1; color: "#1affffff" }

                    // CAPAS DE LA CUENTA (Scrollable 3-column grid with pixel-art front cape preview)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: root.theme ? root.theme.tr("acc_capes") : "CAPAS DE LA CUENTA"
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                font.pixelSize: 10
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                visible: root.activeCapeUrl.length > 0
                                Layout.preferredHeight: 24
                                Layout.preferredWidth: Math.max(88, remCapeTxt.implicitWidth + 18)
                                height: 24; width: Math.max(88, remCapeTxt.implicitWidth + 18); radius: 6
                                color: "#0bffffff"; border.width: 1; border.color: "#1fffffff"
                                Text { id: remCapeTxt; anchors.centerIn: parent; text: root.theme ? root.theme.tr("acc_remove_cape") : "Quitar capa"; color: "#d1d5db"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 10 }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (root.controller) root.controller.set_account_cape(root.controller.active_account_id, "")
                                }
                            }
                        }

                        Text {
                            visible: root.capesList.length === 0
                            text: (root.controller && root.controller.active_account_type !== "Microsoft")
                                ? (root.theme ? root.theme.tr("acc_capes_non_msa") : "Solo disponible para cuentas Microsoft.")
                                : (root.theme ? root.theme.tr("acc_capes_empty") : "Esta cuenta no tiene capas activas.")
                            color: "#9ca3af"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Flickable {
                            visible: root.capesList.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: capesGrid.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            GridLayout {
                                id: capesGrid
                                width: parent.width
                                columns: 3
                                columnSpacing: 10
                                rowSpacing: 10

                                Repeater {
                                    model: root.capesList
                                    delegate: Rectangle {
                                        id: capeDelegateCard
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 68
                                        height: 68
                                        radius: 10
                                        color: modelData.active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.20) : "#2210b981") : "#0bffffff"
                                        border.width: modelData.active ? 1.5 : 1
                                        border.color: modelData.active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                                        Rectangle {
                                            visible: !!modelData.active
                                            anchors.centerIn: parent
                                            width: parent.width - 12
                                            height: 28
                                            radius: 14
                                            color: root.theme ? root.theme.rgba(root.theme.accent, 0.14) : "#2010b981"
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 4

                                            Canvas {
                                                id: capePreviewCanvas
                                                Layout.alignment: Qt.AlignHCenter
                                                Layout.preferredWidth: 22
                                                Layout.preferredHeight: 34
                                                width: 22
                                                height: 34
                                                smooth: false
                                                property string capeTexUrl: modelData.url || ""
                                                onCapeTexUrlChanged: if (capeTexUrl.length > 0) loadImage(capeTexUrl)
                                                Component.onCompleted: if (capeTexUrl.length > 0) loadImage(capeTexUrl)
                                                onImageLoaded: requestPaint()
                                                onPaint: {
                                                    var ctx = getContext("2d")
                                                    ctx.clearRect(0, 0, width, height)
                                                    ctx.imageSmoothingEnabled = false
                                                    if (capeTexUrl.length > 0 && isImageLoaded(capeTexUrl)) {
                                                        ctx.drawImage(capeTexUrl, 1, 1, 10, 16, 1, 1, 20, 32)
                                                    } else {
                                                        ctx.fillStyle = modelData.active ? "#10b981" : "#334155"
                                                        ctx.fillRect(2, 1, 18, 30)
                                                        ctx.fillStyle = "#0f172a"
                                                        ctx.fillRect(5, 5, 12, 16)
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData.alias || "Capa"
                                                color: "#f3f4f6"
                                                font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                                                font.pixelSize: 11
                                                font.bold: !!modelData.active
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (root.controller) root.controller.set_account_cape(root.controller.active_account_id, modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Icon { Layout.preferredWidth: 13; Layout.preferredHeight: 13; width: 13; height: 13; name: "shield"; color: root.theme ? root.theme.accent : "#10b981" }
                            Text {
                                Layout.fillWidth: true
                                text: root.theme ? root.theme.tr("acc_security_note") : "Inyección automática de tokens MSA (`--accessToken`) y propiedades JVM de Ely.by (`-Dminecraft.api.*`)."
                                color: "#9ca3af"
                                font.family: root.theme ? root.theme.monoFont : "Monospace"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
