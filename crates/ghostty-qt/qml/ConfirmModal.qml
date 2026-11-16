import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    property var theme
    property bool isOpen: false
    property string title: ""
    property string message: ""
    property string confirmLabel: "Confirmar"
    property bool isDanger: false
    property bool showInput: false
    property string inputValue: ""
    property string inputPlaceholder: ""
    property var onAcceptedCallback: null

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    z: 130
    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

    function openPrompt(titleText, msgText, placeholder, initialVal, confirmBtn, danger, callback) {
        title = titleText
        message = msgText
        showInput = true
        inputPlaceholder = placeholder || ""
        inputValue = initialVal || ""
        confirmLabel = confirmBtn || "Guardar"
        isDanger = !!danger
        onAcceptedCallback = callback
        isOpen = true
    }

    function openConfirm(titleText, msgText, confirmBtn, danger, callback) {
        title = titleText
        message = msgText
        showInput = false
        inputValue = ""
        confirmLabel = confirmBtn || "Confirmar"
        isDanger = !!danger
        onAcceptedCallback = callback
        isOpen = true
    }

    Rectangle {
        anchors.fill: parent
        color: "#b306080c"
        MouseArea {
            anchors.fill: parent
            onClicked: root.isOpen = false
        }
    }

    Item {
        anchors.centerIn: parent
        width: 420
        height: contentCol.implicitHeight + 40
        scale: root.isOpen ? 1.0 : 0.965
        Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.16, 1.0, 0.3, 1.0] } }

        SoftGlow {
            anchors.fill: parent
            shadowOnly: true
            radius: 18
            shadowBlur: 0.9
            shadowColor: "#e6000000"
            shadowOffsetY: 12
        }

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: root.theme ? root.theme.bgSurface : "#14171e"
            border.width: 1
            border.color: root.isDanger ? "#59ef4444" : (root.theme ? root.theme.borderStrong : "#29ffffff")

            // Block empty-space clicks inside the dialog from hitting the close scrim
            MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: contentCol
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            Text {
                Layout.fillWidth: true
                text: root.title
                color: "#f3f4f6"
                font.family: root.theme ? root.theme.displayFont : "Sans Serif"
                font.pixelSize: 16
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                text: root.message
                color: "#d1d5db"
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            TextField {
                visible: root.showInput
                Layout.fillWidth: true
                text: root.inputValue
                placeholderText: root.inputPlaceholder
                placeholderTextColor: "#6b7280"
                color: "#f3f4f6"
                font.pixelSize: 12
                onTextChanged: root.inputValue = text
                background: Rectangle {
                    radius: 10
                    color: "#12ffffff"
                    border.width: 1
                    border.color: parent.activeFocus ? (root.theme ? root.theme.accent : "#10b981") : "#24ffffff"
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Item { Layout.fillWidth: true }

                Rectangle {
                    height: 34
                    width: 96
                    radius: 10
                    color: cancelArea.containsMouse ? "#1affffff" : "#0dffffff"
                    border.width: 1
                    border.color: "#22ffffff"
                    Text {
                        anchors.centerIn: parent
                        text: root.theme ? root.theme.tr("cancel") : "Cancelar"
                        color: "#d1d5db"
                        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                        font.pixelSize: 12
                        font.bold: true
                    }
                    MouseArea {
                        id: cancelArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.isOpen = false
                    }
                }

                Rectangle {
                    height: 34
                    width: Math.max(108, okText.implicitWidth + 28)
                    radius: 10
                    color: root.isDanger ? "#ef4444" : (root.theme ? root.theme.accent : "#10b981")
                    Text {
                        id: okText
                        anchors.centerIn: parent
                        text: root.confirmLabel
                        color: "#ffffff"
                        font.pixelSize: 12
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var cb = root.onAcceptedCallback
                            var val = root.inputValue
                            root.isOpen = false
                            if (cb) cb(val)
                        }
                    }
                }
            }
        }
        }
    }
}
