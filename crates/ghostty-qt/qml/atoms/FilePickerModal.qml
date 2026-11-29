pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

ModalShell {
    id: root
    property var controller
    property string initialKind: ""
    property string extensionsCsv: "" // ej. "mrpack,zip"
    property string currentDir: ""
    property string parentDir: ""
    property var quickPlaces: []
    property var entries: []
    property string selectedPath: ""
    property string selectedName: ""
    property string acceptLabel: theme ? theme.tr("picker_select") : ""

    signal fileSelected(string filePath)

    modalWidth: 680
    modalMaxHeight: 540
    modalHeight: 500
    headerIcon: "folder"
    onCloseRequested: root.isOpen = false

    function loadDir(targetDir) {
        if (!root.controller) return
        var dirToLoad = targetDir && targetDir.length > 0 ? targetDir : root.controller.default_picker_dir(root.initialKind)
        var raw = root.controller.list_directory_json(dirToLoad, root.extensionsCsv)
        try {
            var data = JSON.parse(raw)
            root.currentDir = data.path || dirToLoad
            root.parentDir = data.parent || ""
            root.quickPlaces = data.quick_places || []
            root.entries = data.entries || []
            root.selectedPath = ""
            root.selectedName = ""
        } catch (e) {
            root.entries = []
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            var targetDir = (root.controller && root.initialKind.length > 0)
                ? root.controller.default_picker_dir(root.initialKind)
                : root.currentDir
            loadDir(targetDir && targetDir.length > 0 ? targetDir : root.currentDir)
        }
    }

    // Barra de navegación y ruta
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        GhostButton {
            theme: root.theme
            buttonHeight: 34
            cornerRadius: 8
            iconName: "chevron_down"
            text: root.theme ? root.theme.tr("picker_up") : ""
            enabledButton: root.parentDir.length > 0 && root.parentDir !== root.currentDir
            onClicked: root.loadDir(root.parentDir)
        }

        GlassInput {
            Layout.fillWidth: true
            theme: root.theme
            boxHeight: 34
            monospace: true
            text: root.currentDir
            placeholderText: "/home/..."
            onAccepted: root.loadDir(text)
        }

        GhostButton {
            theme: root.theme
            compact: true
            buttonHeight: 34
            cornerRadius: 8
            iconName: "refresh"
            tooltipText: root.theme ? root.theme.tr("picker_reload_tip") : ""
            onClicked: root.loadDir(root.currentDir)
        }
    }

    // Cuerpo: Lugares rápidos + Lista de archivos/carpetas
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 12

        // Sidebar de ubicaciones
        Rectangle {
            Layout.preferredWidth: 150
            Layout.fillHeight: true
            radius: 10
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#0fffffff"

            ListView {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4
                clip: true
                model: root.quickPlaces

                delegate: Rectangle {
                    id: qpItem
                    required property var modelData
                    width: ListView.view.width
                    height: 32
                    radius: 7
                    readonly property bool act: root.currentDir === modelData.path
                    color: act
                        ? (root.theme ? root.theme.accentSoft : "#2210b981")
                        : (qpArea.containsMouse ? "#12ffffff" : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 8
                        spacing: 7
                        Icon {
                            Layout.preferredWidth: 13
                            Layout.preferredHeight: 13
                            size: 13
                            name: "folder"
                            color: qpItem.act ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af"
                        }
                        Text {
                            Layout.fillWidth: true
                            text: qpItem.modelData.label || ""
                            color: qpItem.act ? "#f4f6f9" : "#d1d5db"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: qpArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.loadDir(qpItem.modelData.path)
                    }
                }
            }
        }

        // Listado de entradas
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: root.theme ? root.theme.bgCard : "#171b23"
            border.width: 1
            border.color: root.theme ? root.theme.borderHairline : "#0fffffff"
            clip: true

            ListView {
                id: entriesList
                visible: root.entries.length > 0
                anchors.fill: parent
                anchors.margins: 6
                spacing: 3
                clip: true
                model: root.entries
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: entryRow
                    required property var modelData
                    width: ListView.view.width - 4
                    height: 36
                    radius: 7
                    readonly property bool isSel: !modelData.is_dir && root.selectedPath === modelData.path
                    color: isSel
                        ? (root.theme ? root.theme.accentSoft : "#2210b981")
                        : (entArea.containsMouse ? "#12ffffff" : "transparent")
                    border.width: isSel ? 1 : 0
                    border.color: root.theme ? root.theme.accentBorder : "#5510b981"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 9

                        Icon {
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            size: 14
                            name: entryRow.modelData.is_dir ? "folder" : "package"
                            color: entryRow.modelData.is_dir
                                ? "#fbbf24"
                                : (entryRow.isSel ? (root.theme ? root.theme.accent : "#10b981") : "#9ca3af")
                        }

                        Text {
                            Layout.fillWidth: true
                            text: entryRow.modelData.name || ""
                            color: entryRow.isSel ? "#ffffff" : "#e2e7ef"
                            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                            font.pixelSize: 12
                            font.weight: entryRow.modelData.is_dir ? Font.DemiBold : Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: !entryRow.modelData.is_dir
                            text: ((entryRow.modelData.size || 0) / (1024 * 1024) >= 1.0)
                                ? (((entryRow.modelData.size || 0) / (1024 * 1024)).toFixed(1) + " MB")
                                : (Math.max(1, Math.round((entryRow.modelData.size || 0) / 1024)) + " KB")
                            color: "#6b7280"
                            font.family: root.theme ? root.theme.monoFont : "Monospace"
                            font.features: root.theme ? root.theme.tnumFeatures : ({})
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: entArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (entryRow.modelData.is_dir) {
                                root.loadDir(entryRow.modelData.path)
                            } else {
                                root.selectedPath = entryRow.modelData.path
                                root.selectedName = entryRow.modelData.name
                            }
                        }
                        onDoubleClicked: {
                            if (!entryRow.modelData.is_dir) {
                                root.isOpen = false
                                root.fileSelected(entryRow.modelData.path)
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                visible: root.entries.length === 0
                anchors.centerIn: parent
                spacing: 6
                Icon { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 24; Layout.preferredHeight: 24; size: 24; name: "folder"; color: "#4b5563" }
                Text {
                    text: root.theme ? root.theme.tr("picker_empty") : ""
                    color: "#9ca3af"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 12
                }
            }
        }
    }

    // Footer
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text {
            Layout.fillWidth: true
            text: root.selectedName.length > 0
                ? (root.theme ? root.theme.trFmt("picker_file_prefix", root.selectedName) : "")
                : (root.theme ? root.theme.trFmt("picker_filter_prefix", root.extensionsCsv.length > 0 ? root.extensionsCsv : "*") : "")
            color: "#9ca3af"
            font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
            font.pixelSize: 11
            elide: Text.ElideMiddle
        }
        GhostButton {
            theme: root.theme
            buttonHeight: 34
            text: root.theme ? root.theme.tr("cancel") : "Cancelar"
            onClicked: root.isOpen = false
        }
        GhostButton {
            theme: root.theme
            variant: "primary"
            buttonHeight: 34
            iconName: "check"
            enabledButton: root.selectedPath.length > 0
            text: root.acceptLabel
            onClicked: {
                if (root.selectedPath.length > 0) {
                    var picked = root.selectedPath
                    root.isOpen = false
                    root.fileSelected(picked)
                }
            }
        }
    }
}
