import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property var controller

    width: 340
    height: toastCol.implicitHeight
    z: 150

    property ListModel toastsModel: ListModel {}

    Connections {
        target: root.controller
        function onToast_seqChanged() {
            if (!root.controller || root.controller.toast_title.length === 0) return
            root.toastsModel.append({
                kind: root.controller.toast_type,
                title: root.controller.toast_title,
                message: root.controller.toast_message
            })
            if (root.toastsModel.count > 4) {
                root.toastsModel.remove(0)
            }
        }
    }

    Column {
        id: toastCol
        width: parent.width
        spacing: 8

        Repeater {
            model: root.toastsModel
            delegate: Rectangle {
                width: root.width
                height: innerCol.implicitHeight + 20
                radius: 14
                color: root.theme ? root.theme.rgba(root.theme.bgElevated, 0.97) : "#1b1f28"
                border.width: 1
                border.color: model.kind === "error" ? "#66ef4444" :
                              (model.kind === "warning" ? "#66f59e0b" :
                              (root.theme ? root.theme.rgba(root.theme.accent, 0.45) : "#6610b981"))

                Timer {
                    interval: 3800
                    running: true
                    repeat: false
                    onTriggered: {
                        if (index >= 0 && index < root.toastsModel.count) {
                            root.toastsModel.remove(index)
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 4
                        Layout.fillHeight: true
                        radius: 2
                        color: model.kind === "error" ? "#ef4444" :
                               (model.kind === "warning" ? "#f59e0b" :
                               (root.theme ? root.theme.accent : "#10b981"))
                    }

                    Column {
                        id: innerCol
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            width: parent.width
                            text: model.title
                            color: "#f3f4f6"
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: (model.message || "").length > 0
                            width: parent.width
                            text: model.message || ""
                            color: "#9ca3af"
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }

                    MouseArea {
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toastsModel.remove(index)
                        Icon {
                            anchors.centerIn: parent
                            width: 12
                            height: 12
                            name: "x"
                            color: "#9ca3af"
                        }
                    }
                }
            }
        }
    }
}
