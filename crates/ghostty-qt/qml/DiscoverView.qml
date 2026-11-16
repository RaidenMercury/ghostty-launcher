import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property var theme
    property var controller
    property var instancesModel

    radius: 18
    color: root.theme ? root.theme.bgSurface : "#14171e"
    border.width: 1
    border.color: root.theme ? root.theme.borderSubtle : "#1affffff"
    clip: true

    property string projectType: "mod"
    property string query: ""
    property string loaderFilter: instancesModel && instancesModel.selected_loader.length > 0 ? instancesModel.selected_loader : "all"
    property string versionFilter: instancesModel && instancesModel.selected_version.length > 0 ? instancesModel.selected_version : "all"
    property string sortBy: "downloads"
    property var selectedHitForVersions: null

    readonly property var hits: {
        try {
            return JSON.parse(controller ? controller.discover_hits_json : "[]")
        } catch (e) {
            return []
        }
    }

    readonly property var versionsList: {
        try {
            return JSON.parse(controller ? controller.discover_versions_json : "[]")
        } catch (e) {
            return []
        }
    }

    function runSearch() {
        if (!root.controller) return
        root.controller.search_discover(
            root.query,
            root.loaderFilter,
            root.versionFilter,
            root.projectType,
            root.sortBy
        )
    }

    Component.onCompleted: runSearch()
    onVisibleChanged: if (visible && hits.length === 0) runSearch()

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top Filter & Search Header
        Rectangle {
            Layout.fillWidth: true
            height: 112
            color: "#09ffffff"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Project Type Tabs
                    Rectangle {
                        height: 36
                        width: catRow.implicitWidth + 8
                        radius: 10
                        color: "#0dffffff"
                        border.width: 1
                        border.color: "#1fffffff"

                        Row {
                            id: catRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: [
                                    { id: "mod", label: "Mods", icon: "box" },
                                    { id: "modpack", label: "Modpacks", icon: "package" },
                                    { id: "resourcepack", label: "Resource Packs", icon: "palette" },
                                    { id: "shader", label: "Shaders", icon: "activity" }
                                ]
                                delegate: Rectangle {
                                    height: 28
                                    width: cInner.implicitWidth + 20
                                    radius: 8
                                    readonly property bool active: root.projectType === modelData.id
                                    color: active ? (root.theme ? root.theme.accent : "#10b981") : "transparent"

                                    Row {
                                        id: cInner
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Icon {
                                            width: 13; height: 13; name: modelData.icon
                                            color: parent.parent.active ? "#ffffff" : "#d1d5db"
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: modelData.label
                                            color: parent.parent.active ? "#ffffff" : "#d1d5db"
                                            font.pixelSize: 11
                                            font.bold: parent.parent.active
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.projectType = modelData.id
                                            root.runSearch()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Search Bar
                    Rectangle {
                        Layout.preferredWidth: 300
                        height: 36
                        radius: 10
                        color: "#0dffffff"
                        border.width: 1
                        border.color: discSearch.activeFocus ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8
                            Icon { width: 14; height: 14; name: "search"; color: "#9ca3af" }
                            TextField {
                                id: discSearch
                                Layout.fillWidth: true
                                placeholderText: "Buscar en MODRINTH..."
                                placeholderTextColor: "#6b7280"
                                color: "#f3f4f6"
                                font.pixelSize: 12
                                background: Item {}
                                onTextChanged: {
                                    root.query = text
                                    searchDebounce.restart()
                                }
                            }
                        }
                    }
                }

                // Second Filter Row: Loader + Version + Sort + Target Instance
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text { text: "LOADER:"; color: "#9ca3af"; font.pixelSize: 10; font.bold: true }

                    Row {
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "all", label: "Todos" },
                                { id: "fabric", label: "Fabric" },
                                { id: "neoforge", label: "NeoForge" },
                                { id: "forge", label: "Forge" },
                                { id: "quilt", label: "Quilt" }
                            ]
                            delegate: Rectangle {
                                height: 24
                                width: lTxt.implicitWidth + 14
                                radius: 6
                                readonly property bool active: root.loaderFilter.toLowerCase() === modelData.id
                                color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#2210b981") : "#0bffffff"
                                border.width: 1
                                border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"
                                Text {
                                    id: lTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: parent.active ? "#ffffff" : "#d1d5db"
                                    font.pixelSize: 10
                                    font.bold: parent.active
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.loaderFilter = modelData.id
                                        root.runSearch()
                                    }
                                }
                            }
                        }
                    }

                    Text { text: "ORDEN:"; color: "#9ca3af"; font.pixelSize: 10; font.bold: true }

                    Row {
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "downloads", label: "Populares" },
                                { id: "relevance", label: "Relevancia" },
                                { id: "updated", label: "Recientes" }
                            ]
                            delegate: Rectangle {
                                height: 24
                                width: sTxt.implicitWidth + 14
                                radius: 6
                                readonly property bool active: root.sortBy === modelData.id
                                color: active ? (root.theme ? root.theme.rgba(root.theme.accent, 0.22) : "#2210b981") : "#0bffffff"
                                border.width: 1
                                border.color: active ? (root.theme ? root.theme.accent : "#10b981") : "#1fffffff"
                                Text {
                                    id: sTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: parent.active ? "#ffffff" : "#d1d5db"
                                    font.pixelSize: 10
                                    font.bold: parent.active
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.sortBy = modelData.id
                                        root.runSearch()
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.instancesModel && root.instancesModel.selected_id.length > 0 && root.projectType !== "modpack"
                        text: "Destino: " + (root.instancesModel ? root.instancesModel.selected_name : "") +
                              " (" + (root.instancesModel ? root.instancesModel.selected_version : "") + ")"
                        color: "#d1d5db"
                        font.pixelSize: 11
                    }
                }
            }

            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1affffff" }
        }

        Timer {
            id: searchDebounce
            interval: 260
            repeat: false
            onTriggered: root.runSearch()
        }

        // Results List
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            GhosttyMascot {
                visible: root.controller && root.controller.is_searching_discover
                anchors.centerIn: parent
                theme: root.theme
                size: "md"
                mood: "loading"
                caption: "Consultando catálogo de Modrinth..."
            }

            ListView {
                id: resultsList
                visible: !root.controller || !root.controller.is_searching_discover
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8
                clip: true
                model: root.hits

                delegate: Rectangle {
                    width: resultsList.width
                    height: 76
                    radius: 14
                    color: rowArea.containsMouse ? "#12ffffff" : "#08ffffff"
                    border.width: 1
                    border.color: rowArea.containsMouse ? "#26ffffff" : "#14ffffff"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 14

                        Rectangle {
                            width: 50
                            height: 50
                            radius: 10
                            color: "#22000000"
                            border.width: 1
                            border.color: "#1fffffff"

                            Image {
                                anchors.fill: parent
                                anchors.margins: 2
                                source: modelData.icon_url || "qrc:/qt/qml/com/ghostty/launcher/assets/minecraft-icon.png"
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 3

                            Row {
                                spacing: 8
                                Text {
                                    text: modelData.title || ""
                                    color: "#f3f4f6"
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "por " + (modelData.author || "Modrinth")
                                    color: "#9ca3af"
                                    font.pixelSize: 11
                                }
                            }

                            Text {
                                width: parent.width
                                text: modelData.description || ""
                                color: "#d1d5db"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }

                            Text {
                                text: ((modelData.downloads || 0) / 1000).toFixed(0) + "k descargas · " + (modelData.categories || []).slice(0, 4).join(", ")
                                color: "#9ca3af"
                                font.family: "Monospace"
                                font.pixelSize: 10
                            }
                        }

                        // Select specific version button
                        Rectangle {
                            height: 32
                            width: verRow.implicitWidth + 18
                            radius: 8
                            color: verArea.containsMouse ? "#1affffff" : "#0dffffff"
                            border.width: 1
                            border.color: "#22ffffff"

                            Row {
                                id: verRow
                                anchors.centerIn: parent
                                spacing: 5
                                Icon { width: 12; height: 12; name: "sliders"; color: "#d1d5db"; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Versiones"; color: "#d1d5db"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                            }

                            MouseArea {
                                id: verArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedHitForVersions = modelData
                                    if (root.controller) {
                                        root.controller.load_project_versions(
                                            modelData.project_id,
                                            root.loaderFilter,
                                            root.versionFilter
                                        )
                                    }
                                }
                            }
                        }

                        // Install button
                        Rectangle {
                            height: 32
                            width: instBtnRow.implicitWidth + 22
                            radius: 8
                            color: root.theme ? root.theme.accent : "#10b981"

                            Row {
                                id: instBtnRow
                                anchors.centerIn: parent
                                spacing: 6
                                Icon { width: 12; height: 12; name: "download"; color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: modelData.project_type === "modpack" ? "Crear Estancia" : "Instalar"
                                    color: "#ffffff"
                                    font.pixelSize: 11
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.controller) return
                                    root.controller.install_discover_item(
                                        root.instancesModel ? root.instancesModel.selected_id : "",
                                        modelData.project_id,
                                        modelData.title,
                                        modelData.project_type || root.projectType,
                                        modelData.icon_url || "",
                                        root.instancesModel && root.instancesModel.selected_loader.length > 0 ? root.instancesModel.selected_loader : root.loaderFilter,
                                        root.instancesModel && root.instancesModel.selected_version.length > 0 ? root.instancesModel.selected_version : root.versionFilter,
                                        ""
                                    )
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        z: -1
                        hoverEnabled: true
                    }
                }
            }
        }
    }

    // Version Selector Modal Drawer
    Rectangle {
        visible: root.selectedHitForVersions !== null
        anchors.fill: parent
        color: "#b306080c"
        z: 50

        MouseArea {
            anchors.fill: parent
            onClicked: root.selectedHitForVersions = null
        }

        Rectangle {
            anchors.centerIn: parent
            width: 580
            height: 440
            radius: 18
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.theme ? root.theme.borderStrong : "#29ffffff"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedHitForVersions ? ("Versiones · " + root.selectedHitForVersions.title) : ""
                        color: "#f3f4f6"
                        font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                        font.pixelSize: 16
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        width: 28; height: 28
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedHitForVersions = null
                        Icon { anchors.centerIn: parent; width: 14; height: 14; name: "x"; color: "#9ca3af" }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#1affffff" }

                ListView {
                    id: verListView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.versionsList

                    delegate: Rectangle {
                        width: verListView.width
                        height: 46
                        radius: 10
                        color: "#0bffffff"
                        border.width: 1
                        border.color: "#1affffff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Column {
                                Layout.fillWidth: true
                                Text {
                                    text: (modelData.name || modelData.version_number || "")
                                    color: "#f3f4f6"
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: (modelData.loaders || []).join(", ").toUpperCase() + " · MC " + (modelData.game_versions || []).slice(0, 3).join(", ")
                                    color: "#9ca3af"
                                    font.family: "Monospace"
                                    font.pixelSize: 10
                                }
                            }

                            Rectangle {
                                height: 28
                                width: 84
                                radius: 7
                                color: root.theme ? root.theme.accent : "#10b981"
                                Text {
                                    anchors.centerIn: parent
                                    text: "Instalar"
                                    color: "#ffffff"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.controller && root.selectedHitForVersions) {
                                            root.controller.install_discover_item(
                                                root.instancesModel ? root.instancesModel.selected_id : "",
                                                root.selectedHitForVersions.project_id,
                                                root.selectedHitForVersions.title,
                                                root.selectedHitForVersions.project_type || root.projectType,
                                                root.selectedHitForVersions.icon_url || "",
                                                root.loaderFilter,
                                                root.versionFilter,
                                                modelData.id
                                            )
                                        }
                                        root.selectedHitForVersions = null
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
