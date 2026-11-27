import QtQuick
import ".."
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property var theme
    property alias text: inputField.text
    property string placeholderText: ""
    property string leftIcon: ""
    property bool monospace: false
    property int boxHeight: 38
    property int cornerRadius: 10
    property alias echoMode: inputField.echoMode
    property alias inputFocus: inputField.activeFocus

    signal accepted()
    signal edited(string value)

    implicitHeight: boxHeight
    Layout.minimumWidth: 0
    Layout.preferredHeight: boxHeight
    radius: cornerRadius
    color: root.theme ? root.theme.inputBg : "#b8090b0f"
    border.width: inputField.activeFocus ? 1.5 : 1
    border.color: inputField.activeFocus
        ? (root.theme ? root.theme.rgba(root.theme.accent, 0.72) : "#10b981")
        : (root.theme ? root.theme.borderSubtle : "#14ffffff")

    Behavior on border.color { ColorAnimation { duration: 140 } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 11
        anchors.rightMargin: 11
        spacing: 8

        Icon {
            visible: root.leftIcon.length > 0
            Layout.preferredWidth: 14
            Layout.preferredHeight: 14
            name: root.leftIcon
            color: inputField.activeFocus
                ? (root.theme ? root.theme.accent : "#10b981")
                : (root.theme ? root.theme.textSubtle : "#6b7280")
        }

        TextField {
            id: inputField
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: TextInput.AlignVCenter
            placeholderText: root.placeholderText
            placeholderTextColor: "#5e697a"
            color: root.theme ? root.theme.textPrimary : "#f4f6f9"
            selectionColor: root.theme ? root.theme.accent : "#10b981"
            font.family: root.monospace
                ? (root.theme ? root.theme.monoFont : "Monospace")
                : (root.theme ? root.theme.bodyFont : "Sans Serif")
            font.pixelSize: 12
            background: Item {}
            onAccepted: root.accepted()
            onTextEdited: root.edited(text)
            onEditingFinished: root.edited(text)
        }
    }
}
