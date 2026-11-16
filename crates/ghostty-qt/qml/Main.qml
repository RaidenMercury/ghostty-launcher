import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import com.ghostty.launcher 1.0

ApplicationWindow {
    id: rootWindow
    width: 1100
    height: 720
    minimumWidth: 800
    minimumHeight: 520
    visible: true
    color: Theme.bgVoid
    title: "Ghostty Launcher (Native Qt6)"

    property int currentTab: 0
    readonly property var tabLabels: ["Estancias", "Explorar", "Mods", "Ajustes"]

    FontLoader {
        id: minecraftFont
        source: "qrc:/qt/qml/com/ghostty/launcher/assets/fonts/Minecraft.otf"
    }

    LauncherController {
        id: controller
    }

    InstanceListModel {
        id: instancesModel
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Isla Dinamica nativa con SpringAnimation en reposo 0% CPU
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 78

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 16

                // Marca limpia con mascota
                RowLayout {
                    spacing: 12
                    Image {
                        source: "qrc:/qt/qml/com/ghostty/launcher/assets/ghostty-96.png"
                        width: 40
                        height: 40
                        sourceSize.width: 96
                        sourceSize.height: 96
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Row {
                        spacing: 6
                        Text {
                            text: "GHOSTTY"
                            color: Theme.textPrimary
                            font.family: minecraftFont.status === FontLoader.Ready ? minecraftFont.name : Qt.application.font.family
                            font.pixelSize: 18
                            font.bold: true
                        }
                        Text {
                            text: "LAUNCHER"
                            color: Theme.accent
                            font.family: minecraftFont.status === FontLoader.Ready ? minecraftFont.name : Qt.application.font.family
                            font.pixelSize: 18
                            font.bold: true
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Capsula central Isla Dinamica
                Rectangle {
                    id: islandPill
                    implicitHeight: 52
                    implicitWidth: islandRow.implicitWidth + 20
                    radius: 26
                    color: Theme.bgSurface
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Behavior on implicitWidth {
                        NumberAnimation { duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.workbenchEasing }
                    }

                    Row {
                        id: islandRow
                        anchors.centerIn: parent
                        spacing: 6

                        Item {
                            width: tabsRow.width
                            height: 40

                            Rectangle {
                                id: activeTabPill
                                y: 2
                                height: 36
                                radius: 18
                                color: Theme.accent
                                x: rootWindow.currentTab * 94
                                width: 88

                                Behavior on x {
                                    SpringAnimation { spring: 4.5; damping: 0.42 }
                                }
                            }

                            Row {
                                id: tabsRow
                                spacing: 6
                                Repeater {
                                    model: rootWindow.tabLabels
                                    delegate: Item {
                                        width: 88
                                        height: 40
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.pixelSize: 12
                                            font.weight: rootWindow.currentTab === index ? Font.Bold : Font.Medium
                                            color: rootWindow.currentTab === index ? Theme.accentFg : Theme.textSecondary
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: rootWindow.currentTab = index
                                        }
                                    }
                                }
                            }
                        }

                        // Pildora de actividad en vivo durante lanzamiento o juego
                        Row {
                            visible: controller.is_launching || controller.playing_instance_id !== ""
                            spacing: 8
                            height: 40
                            leftPadding: 10

                            Rectangle {
                                width: 1
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.borderSubtle
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Text {
                                    text: controller.progress_stage !== "" ? controller.progress_stage : "En juego"
                                    color: Theme.textPrimary
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    width: 140
                                }
                                Rectangle {
                                    width: 140
                                    height: 4
                                    radius: 2
                                    color: "#1affffff"
                                    Rectangle {
                                        height: parent.height
                                        radius: 2
                                        color: Theme.accent
                                        width: parent.width * Math.min(1, Math.max(0.06, controller.progress_current / Math.max(1, controller.progress_total)))
                                        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }

                            Rectangle {
                                width: 66
                                height: 28
                                radius: 14
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#33ef4444"
                                border.color: "#55ef4444"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Detener"
                                    color: "#fecaca"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controller.stop_game()
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Capsula de cuenta + selector rapido de tema para prueba visual
                RowLayout {
                    spacing: 8

                    Rectangle {
                        height: 38
                        implicitWidth: acctRow.implicitWidth + 24
                        radius: 19
                        color: Theme.bgSurface
                        border.width: 1
                        border.color: Theme.borderSubtle
                        Row {
                            id: acctRow
                            anchors.centerIn: parent
                            spacing: 8
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.accent
                            }
                            Text {
                                text: controller.account_name + " (" + controller.account_type + ")"
                                color: Theme.textPrimary
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: controller.cycle_account()
                        }
                    }
                }
            }
        }

        // Contenido principal Fase A (Instancias + Hero + Tema)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            Layout.bottomMargin: 16
            spacing: 20

            // Barra lateral de instancias (QAbstractListModel nativo)
            Rectangle {
                Layout.preferredWidth: 340
                Layout.fillHeight: true
                radius: Theme.radiusPanel
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "ESTANCIAS (" + instancesModel.count + ")"
                            color: Theme.textMuted
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            width: 74; height: 24; radius: 8
                            color: Theme.bgCard
                            border.color: Theme.borderSubtle
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "Recargar"
                                color: Theme.textSecondary
                                font.pixelSize: 11
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: instancesModel.reload()
                            }
                        }
                    }

                    ListView {
                        id: instListView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 8
                        model: instancesModel

                        delegate: Rectangle {
                            required property int index
                            required property string instanceId
                            required property string name
                            required property string mcVersion
                            required property string loader
                            required property bool favorite

                            width: instListView.width
                            height: 68
                            radius: Theme.radiusCard
                            color: instancesModel.selected_id === instanceId ? Theme.bgElevated : Theme.bgCard
                            border.width: 1
                            border.color: instancesModel.selected_id === instanceId ? Theme.accent : Theme.borderSubtle

                            Behavior on color { ColorAnimation { duration: Theme.durationMicroMs } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                Rectangle {
                                    width: 40; height: 40; radius: 10
                                    color: "#26000000"
                                    border.color: Theme.borderSubtle
                                    Image {
                                        anchors.centerIn: parent
                                        width: 26; height: 26
                                        source: "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png"
                                        fillMode: Image.PreserveAspectFit
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: name
                                        color: Theme.textPrimary
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: loader.toUpperCase() + " · " + mcVersion
                                        color: Theme.textMuted
                                        font.pixelSize: 11
                                    }
                                }

                                Text {
                                    text: favorite ? "★" : "☆"
                                    color: favorite ? Theme.accent : Theme.textMuted
                                    font.pixelSize: 16
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: instancesModel.toggle_favorite(instanceId)
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                z: -1
                                cursorShape: Qt.PointingHandCursor
                                onClicked: instancesModel.select_index(index)
                            }
                        }
                    }
                }
            }

            // Panel derecho Hero + pruebas rapidas de tema/logs
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.radiusPanel
                color: Theme.bgSurface
                border.width: 1
                border.color: Theme.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 18

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 18

                        Rectangle {
                            width: 72; height: 72; radius: 14
                            color: "#22000000"
                            border.color: Theme.borderSubtle
                            Image {
                                anchors.centerIn: parent
                                width: 50; height: 50
                                source: "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png"
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                implicitWidth: loaderBadgeText.implicitWidth + 16
                                height: 22
                                radius: 6
                                color: Theme.accentSoft
                                border.color: Theme.accentBorder
                                border.width: 1
                                Text {
                                    id: loaderBadgeText
                                    anchors.centerIn: parent
                                    text: (instancesModel.selected_loader || "fabric").toUpperCase() + " · " + (instancesModel.selected_mc_version || "-")
                                    color: Theme.textPrimary
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                            }
                            Text {
                                text: instancesModel.selected_name !== "" ? instancesModel.selected_name : "Sin instancias configuradas"
                                color: Theme.textPrimary
                                font.family: minecraftFont.status === FontLoader.Ready ? minecraftFont.name : Qt.application.font.family
                                font.pixelSize: 28
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "RAM máx: " + (instancesModel.selected_memory_max_mb / 1024).toFixed(1) + " GB · Tiempo jugado: " + instancesModel.selected_play_time_minutes + " min"
                                color: Theme.textMuted
                                font.pixelSize: 12
                            }
                        }

                        Rectangle {
                            id: playButton
                            implicitWidth: 152
                            height: 48
                            radius: Theme.radiusControl
                            color: Theme.accent
                            opacity: instancesModel.selected_id === "" ? 0.5 : 1.0
                            scale: playArea.pressed ? 0.97 : (playArea.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.workbenchEasing } }

                            Text {
                                anchors.centerIn: parent
                                text: controller.playing_instance_id === instancesModel.selected_id && instancesModel.selected_id !== ""
                                      ? "EN JUEGO"
                                      : (controller.is_launching ? "INICIANDO..." : "JUGAR AHORA")
                                color: Theme.accentFg
                                font.family: minecraftFont.status === FontLoader.Ready ? minecraftFont.name : Qt.application.font.family
                                font.pixelSize: 15
                                font.bold: true
                            }

                            MouseArea {
                                id: playArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (instancesModel.selected_id !== "") {
                                        controller.launch_instance(instancesModel.selected_id)
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSubtle }

                    // Selector rapido de paleta para verificar reactividad de tema Qt6 QML
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { text: "Tema:"; color: Theme.textMuted; font.pixelSize: 12 }
                        Repeater {
                            model: ["obsidian", "cobalt", "ember", "crimson", "teal"]
                            delegate: Rectangle {
                                implicitWidth: presetTxt.implicitWidth + 20
                                height: 28; radius: 8
                                color: Theme.preset === modelData ? Theme.accentSoft : Theme.bgCard
                                border.width: 1
                                border.color: Theme.preset === modelData ? Theme.accent : Theme.borderSubtle
                                Text {
                                    id: presetTxt
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: Theme.textPrimary
                                    font.pixelSize: 11
                                    font.capitalization: Font.Capitalize
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Theme.applyPreset(modelData)
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    // Visor compacto de estado / ultimo log
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radiusCard
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderSubtle

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 8
                            Text {
                                text: "DIAGNÓSTICO DE PUENTE NATIVO (FASE A · ghostty-core + Qt6 QML)"
                                color: Theme.textMuted
                                font.pixelSize: 11
                                font.weight: Font.Bold
                            }
                            Text {
                                text: controller.status_error !== "" ? ("Error: " + controller.status_error) : (controller.last_log_line !== "" ? controller.last_log_line : "Listo. Selecciona una instancia y pulsa JUGAR AHORA o prueba la transición de la Isla Dinámica.")
                                color: controller.status_error !== "" ? Theme.danger : Theme.textSecondary
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }
        }
    }
}
