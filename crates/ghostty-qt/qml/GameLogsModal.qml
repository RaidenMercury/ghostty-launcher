import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "atoms"

ModalShell {
    id: root
    property var controller
    property var instancesModel

    property string targetInstanceId: ""
    property string levelFilter: "all" // "all" | "errors" | "warnings"
    property string searchQuery: ""
    property bool autoScroll: true
    property bool diagDismissed: false
    property bool diagRequested: false

    readonly property string effectiveInstanceId: (root.targetInstanceId && root.targetInstanceId.length > 0)
        ? root.targetInstanceId
        : (root.instancesModel ? root.instancesModel.selected_id : "")
    readonly property string effectiveInstanceName: {
        var tid = root.effectiveInstanceId
        if (tid && root.instancesModel && root.instancesModel.all_instances_json) {
            try {
                var arr = JSON.parse(root.instancesModel.all_instances_json)
                for (var i = 0; i < arr.length; i++) {
                    if (arr[i] && arr[i].id === tid) return arr[i].name
                }
            } catch (e) {}
        }
        return root.instancesModel ? root.instancesModel.selected_name : "Minecraft"
    }

    modalWidth: 860
    modalMaxHeight: 630
    modalHeight: Math.min(root.height > 80 ? (root.height - 56) : 610, 610)
    title: (root.theme ? root.theme.tr("logs_title") : "Consola") + " · " + root.effectiveInstanceName
    subtitle: {
        var playing = root.controller && root.controller.playing_instance_id.length > 0
            && root.effectiveInstanceId === root.controller.playing_instance_id
        var base = playing ? (root.theme ? root.theme.tr("logs_running") : "") : (root.theme ? root.theme.tr("logs_finished") : "")
        return root.theme ? root.theme.trFmt("logs_lines_fmt", base, root.logLines.length) : base
    }
    headerIcon: "terminal"
    onCloseRequested: root.isOpen = false

    headerExtra: [
        GhostButton {
            theme: root.theme; compact: true; buttonHeight: 32; cornerRadius: 9
            iconName: (root.controller && root.controller.is_analyzing_crash) ? "loader" : "sparkles"
            spinning: root.controller && root.controller.is_analyzing_crash
            tooltipText: (root.controller && root.controller.is_analyzing_crash)
                ? (root.theme ? root.theme.tr("logs_diagnosing") : "")
                : (root.theme ? root.theme.tr("logs_diagnose_tip") : "")
            onClicked: {
                root.diagDismissed = false
                root.diagRequested = true
                if (root.controller && root.effectiveInstanceId.length > 0) {
                    root.controller.analyze_instance_crash(root.effectiveInstanceId)
                }
            }
        },
        GhostButton {
            theme: root.theme; compact: true; buttonHeight: 32; cornerRadius: 9; iconName: "copy"
            tooltipText: root.theme ? root.theme.tr("logs_copy_tip") : ""
            onClicked: { logCopyHelper.selectAll(); logCopyHelper.copy() }
        },
        GhostButton {
            theme: root.theme; compact: true; buttonHeight: 32; cornerRadius: 9; iconName: "trash"
            tooltipText: root.theme ? root.theme.tr("logs_clear_tip") : ""
            onClicked: {
                root.diagRequested = false
                root.diagDismissed = true
                root.levelFilter = "all"
                root.searchQuery = ""
                if (root.controller) root.controller.clear_logs()
            }
        },
        GhostButton {
            visible: root.controller && root.controller.playing_instance_id.length > 0
            theme: root.theme; variant: "danger"; buttonHeight: 32; cornerRadius: 9; iconName: "square"; iconFilled: true; pixelSize: 11
            text: root.theme ? root.theme.tr("stop_short") : ""
            onClicked: if (root.controller) root.controller.stop_instance()
        }
    ]

    readonly property var logLines: {
        try { return JSON.parse(controller ? controller.logs_json : "[]") }
        catch (e) { return [] }
    }
    readonly property var crashAnalysis: {
        try { return JSON.parse(controller ? controller.crash_analysis_json : "null") }
        catch (e) { return null }
    }

    function isErrorLine(line) {
        if (!line) return false
        return line.indexOf("ERROR") >= 0
            || line.indexOf("FATAL") >= 0
            || line.indexOf("Exception") >= 0
            || line.indexOf("Caused by:") >= 0
    }

    function isWarnLine(line) {
        if (!line || isErrorLine(line)) return false
        return line.indexOf("WARN") >= 0
    }

    readonly property int liveErrorCount: {
        var c = 0
        for (var i = 0; i < logLines.length; i++) if (isErrorLine(logLines[i])) c++
        return c
    }

    readonly property int liveWarnCount: {
        var c = 0
        for (var i = 0; i < logLines.length; i++) if (isWarnLine(logLines[i])) c++
        return c
    }

    readonly property var displayedEntries: {
        var q = root.searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < logLines.length; i++) {
            var line = logLines[i]
            if (root.levelFilter === "errors" && !isErrorLine(line)) continue
            if (root.levelFilter === "warnings" && !isWarnLine(line)) continue
            if (q.length > 0 && line.toLowerCase().indexOf(q) < 0) continue
            out.push({ num: i + 1, text: line, isErr: isErrorLine(line), isWarn: isWarnLine(line) })
        }
        return out
    }

    onLogLinesChanged: {
        if (root.autoScroll && root.isOpen) scrollEndTimer.restart()
    }

    onIsOpenChanged: {
        if (controller) {
            controller.set_logs_modal_open_flush(isOpen)
        }
        if (isOpen && controller && effectiveInstanceId.length > 0) {
            diagRequested = false
            diagDismissed = false
            levelFilter = "all"
            searchQuery = ""
            controller.load_instance_logs(effectiveInstanceId)
            scrollEndTimer.restart()
        } else if (!isOpen) {
            targetInstanceId = ""
        }
    }

    Timer {
        id: scrollEndTimer
        interval: 60
        onTriggered: if (logsList.count > 0) logsList.positionViewAtEnd()
    }

    TextEdit { id: logCopyHelper; visible: false; text: root.logLines.join("\n") }

    // Barra unificada de herramientas y filtros (misma estética del launcher)
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        PillFilter {
            theme: root.theme; pillHeight: 30; filledAccent: true
            label: root.theme ? root.theme.tr("logs_filter_all") : ""; count: root.logLines.length
            active: root.levelFilter === "all"
            onClicked: root.levelFilter = "all"
        }
        PillFilter {
            theme: root.theme; pillHeight: 30
            label: root.theme ? root.theme.tr("logs_filter_errors") : ""; count: root.liveErrorCount
            active: root.levelFilter === "errors"
            onClicked: root.levelFilter = (root.levelFilter === "errors" ? "all" : "errors")
        }
        PillFilter {
            theme: root.theme; pillHeight: 30
            label: root.theme ? root.theme.tr("logs_filter_warns") : ""; count: root.liveWarnCount
            active: root.levelFilter === "warnings"
            onClicked: root.levelFilter = (root.levelFilter === "warnings" ? "all" : "warnings")
        }

        GlassInput {
            Layout.fillWidth: true
            theme: root.theme
            boxHeight: 30
            cornerRadius: 9
            leftIcon: "search"
            placeholderText: root.theme ? root.theme.tr("logs_filter_ph") : ""
            text: root.searchQuery
            onEdited: function(v) { root.searchQuery = v }
        }

        GhostButton {
            theme: root.theme; compact: true; buttonHeight: 30; cornerRadius: 9; iconName: "pin"
            variant: root.autoScroll ? "accent_subtle" : "ghost"
            tooltipText: root.theme ? root.theme.tr("logs_autoscroll_tip") : ""
            onClicked: {
                root.autoScroll = !root.autoScroll
                if (root.autoScroll) logsList.positionViewAtEnd()
            }
        }

        GhostButton {
            theme: root.theme; compact: true; buttonHeight: 30; cornerRadius: 9; iconName: "chevron_down"
            tooltipText: root.theme ? root.theme.tr("logs_to_bottom_tip") : ""
            onClicked: logsList.positionViewAtEnd()
        }
    }

    // Banner de diagnóstico estructurado (siempre visible tras diagnosticar o ante crashes)
    Rectangle {
        id: diagPanel
        readonly property bool hasDiagnoses: root.crashAnalysis !== null && root.crashAnalysis.diagnoses && root.crashAnalysis.diagnoses.length > 0
        readonly property bool hasIssues: hasDiagnoses || root.liveErrorCount > 0 || (root.crashAnalysis !== null && root.crashAnalysis.supported === false)
        visible: !root.diagDismissed && (hasDiagnoses || (root.diagRequested && root.crashAnalysis !== null))
        Layout.fillWidth: true
        Layout.preferredHeight: diagCol.implicitHeight + 18
        radius: 11
        color: hasIssues ? "#1cf59e0b" : "#1810b981"
        border.width: 1
        border.color: hasIssues ? "#55f59e0b" : "#4410b981"

        ColumnLayout {
            id: diagCol; anchors.fill: parent; anchors.margins: 10; spacing: 8

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Icon {
                    Layout.preferredWidth: 15; Layout.preferredHeight: 15
                    name: diagPanel.hasIssues ? "alert" : "check"
                    color: diagPanel.hasIssues ? "#fbbf24" : "#34d399"
                }
                Text {
                    Layout.fillWidth: true
                    color: diagPanel.hasIssues ? "#fde68a" : "#a7f3d0"
                    font.family: root.theme ? root.theme.bodyFont : "Sans Serif"
                    font.pixelSize: 11; font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                    text: {
                        if (root.crashAnalysis && root.crashAnalysis.supported === false) {
                            return root.crashAnalysis.reason_if_unsupported || (root.theme ? root.theme.tr("logs_diag_unsupported") : "")
                        }
                        if (diagPanel.hasDiagnoses) {
                            return root.theme ? root.theme.trFmt("logs_diag_found_fmt", root.crashAnalysis.diagnoses.length, root.crashAnalysis.source_file || "logs") : ""
                        }
                        if (root.liveErrorCount > 0) {
                            return root.theme ? root.theme.trFmt("logs_diag_unknown_fmt", root.liveErrorCount) : ""
                        }
                        var src = (root.crashAnalysis && root.crashAnalysis.source_file) ? root.crashAnalysis.source_file : (root.theme ? root.theme.tr("logs_diag_console_src") : "logs")
                        return root.theme ? root.theme.trFmt("logs_diag_healthy_fmt", src) : ""
                    }
                }
                GhostButton {
                    theme: root.theme; compact: true; buttonHeight: 24; cornerRadius: 7; iconName: "close"; pixelSize: 10
                    onClicked: root.diagDismissed = true
                }
            }

            Repeater {
                model: (root.crashAnalysis && root.crashAnalysis.diagnoses) ? root.crashAnalysis.diagnoses : []
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: dRow.implicitHeight + 12
                    radius: 8
                    color: "#22090b0f"
                    border.width: 1; border.color: "#22f59e0b"
                    RowLayout {
                        id: dRow; anchors.fill: parent; anchors.margins: 8; spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { Layout.fillWidth: true; text: (modelData.title || "") + " — " + (modelData.summary || ""); color: "#fef3c7"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 11; wrapMode: Text.WordWrap }
                            Text { visible: (modelData.evidence || "").length > 0; Layout.fillWidth: true; text: modelData.evidence || ""; color: "#9ca3af"; font.family: root.theme ? root.theme.monoFont : "Monospace"; font.pixelSize: 10; elide: Text.ElideRight }
                        }
                        GhostButton {
                            visible: (modelData.action_label || "").length > 0
                            theme: root.theme; variant: "accent_subtle"; buttonHeight: 28; cornerRadius: 8; pixelSize: 11; text: modelData.action_label || ""
                            onClicked: if (root.controller && root.effectiveInstanceId.length > 0) root.controller.apply_crash_fix(root.effectiveInstanceId, modelData.action_kind || "", modelData.action_payload || "")
                        }
                    }
                }
            }
        }
    }

    // Viewport oscuro de consola estructurada con gutter numérico, barra de severidad y botón flotante al fondo
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 12
        color: "#090b0f"
        border.width: 1
        border.color: root.theme ? root.theme.borderSubtle : "#14ffffff"
        clip: true

        ListView {
            id: logsList
            visible: root.displayedEntries.length > 0
            anchors.fill: parent
            anchors.margins: 10
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: root.displayedEntries
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                required property var modelData
                width: logsList.width - 6
                height: Math.max(20, logLineTxt.implicitHeight + 5)
                radius: 5
                color: modelData.isErr ? "#1aef4444" : (modelData.isWarn ? "#12f59e0b" : "transparent")

                Rectangle {
                    visible: modelData.isErr || modelData.isWarn
                    width: 3
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 2; anchors.bottomMargin: 2
                    radius: 1.5
                    color: modelData.isErr ? "#ef4444" : "#f59e0b"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 6
                    spacing: 10

                    Text {
                        Layout.preferredWidth: 34
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 2
                        horizontalAlignment: Text.AlignRight
                        text: "" + modelData.num
                        color: modelData.isErr ? "#fca5a5" : "#4b5563"
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.features: root.theme ? root.theme.tnumFeatures : ({})
                        font.pixelSize: 10
                    }

                    Text {
                        id: logLineTxt
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: modelData.text
                        color: modelData.isErr ? "#fecaca" : (modelData.isWarn ? "#fde68a" : "#cbd5e1")
                        font.family: root.theme ? root.theme.monoFont : "Monospace"
                        font.pixelSize: 11
                        wrapMode: Text.WrapAnywhere
                    }
                }
            }
        }

        // Empty State limpio con mascota
        ColumnLayout {
            visible: root.displayedEntries.length === 0
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 360)
            spacing: 10
            GhosttyMascot { Layout.alignment: Qt.AlignHCenter; theme: root.theme; size: "sm"; mood: "sleeping"; showFrame: false }
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: root.logLines.length === 0
                    ? (root.theme ? root.theme.tr("logs_empty_none") : "")
                    : (root.theme ? root.theme.tr("logs_empty_filter") : "")
                color: "#9ca3af"; font.family: root.theme ? root.theme.bodyFont : "Sans Serif"; font.pixelSize: 12
            }
        }

        // Botón flotante rápido cuando el usuario subió en el historial
        GhostButton {
            visible: root.displayedEntries.length > 0 && !logsList.atYEnd
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 16
            anchors.bottomMargin: 12
            theme: root.theme
            variant: "accent_subtle"
            compact: true
            buttonHeight: 30
            cornerRadius: 15
            iconName: "chevron_down"
            tooltipText: root.theme ? root.theme.tr("logs_to_bottom_tip") : ""
            onClicked: logsList.positionViewAtEnd()
        }
    }
}
