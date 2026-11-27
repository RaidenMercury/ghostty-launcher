import QtQuick
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root

    modalWidth: 510
    modalMaxHeight: 420
    headerIcon: isDanger ? "alert" : "help"
    onCloseRequested: root.isOpen = false

    property string bodyMessage: ""
    property string confirmLabel: "Confirmar"
    property bool isDanger: false
    property bool showInput: false
    property string inputValue: ""
    property string inputPlaceholder: ""
    property var confirmCallback: null

    function openConfirm(t, msg, cLabel, danger, cb) {
        title = t; subtitle = ""; bodyMessage = msg || ""; confirmLabel = cLabel || "Confirmar"; isDanger = !!danger
        showInput = false; inputValue = ""; confirmCallback = cb; isOpen = true
    }

    function openPrompt(t, msg, placeholder, initialVal, cLabel, danger, cb) {
        title = t; subtitle = ""; bodyMessage = msg || ""; inputPlaceholder = placeholder || ""; inputValue = initialVal || ""
        confirmLabel = cLabel || "Aceptar"; isDanger = !!danger; showInput = true
        confirmCallback = cb; isOpen = true
    }

    Text {
        visible: root.bodyMessage.length > 0
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        text: root.bodyMessage
        color: "#d1d5db"
        font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
        font.pixelSize: 12
        lineHeight: 1.38
        wrapMode: Text.WordWrap
    }

    GlassInput {
        visible: root.showInput
        Layout.fillWidth: true
        theme: root.theme
        placeholderText: root.inputPlaceholder
        text: root.inputValue
        onEdited: function(v) { root.inputValue = v }
        onAccepted: {
            var cb = root.confirmCallback; var val = root.inputValue; root.isOpen = false
            if (cb) cb(val)
        }
    }

    RowLayout {
        Layout.fillWidth: true; Layout.topMargin: 4
        Item { Layout.fillWidth: true }
        GhostButton { theme: root.theme; buttonHeight: 34; text: root.theme ? root.theme.tr("cancel") : "Cancelar"; onClicked: root.isOpen = false }
        GhostButton {
            theme: root.theme; buttonHeight: 34; variant: root.isDanger ? "danger" : "primary"; text: root.confirmLabel
            onClicked: {
                var cb = root.confirmCallback; var val = root.inputValue; root.isOpen = false
                if (cb) { if (root.showInput) cb(val); else cb() }
            }
        }
    }
}
