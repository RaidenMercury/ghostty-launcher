pragma Singleton
import QtQuick

QtObject {
    id: root

    property string preset: "obsidian"
    property color bgVoid: "#0c0e12"
    property color bgSurface: "#12151b"
    property color bgCard: "#171b23"
    property color bgElevated: "#1d222c"
    property color accent: "#10b981"
    property color accentSoft: "#2210b981"
    property color accentBorder: "#6610b981"
    property color accentFg: "#04140d"

    property color textPrimary: "#f1f5f9"
    property color textSecondary: "#cbd5e1"
    property color textMuted: "#94a3b8"
    property color borderSubtle: "#14ffffff"
    property color borderMedium: "#1fffffff"
    property color danger: "#f43f5e"

    readonly property int radiusPanel: 14
    readonly property int radiusCard: 12
    readonly property int radiusControl: 10
    readonly property int durationPanelMs: 180
    readonly property int durationMicroMs: 120
    readonly property var workbenchEasing: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]

    function applyPreset(name) {
        preset = name
        if (name === "cobalt") {
            bgVoid = "#0b0f14"; bgSurface = "#11161f"; bgCard = "#161c28"; bgElevated = "#1d2534"
            accent = "#3b82f6"; accentSoft = "#223b82f6"; accentBorder = "#663b82f6"; accentFg = "#ffffff"
        } else if (name === "ember") {
            bgVoid = "#110f0d"; bgSurface = "#171411"; bgCard = "#1e1a16"; bgElevated = "#26211c"
            accent = "#f59e0b"; accentSoft = "#22f59e0b"; accentBorder = "#66f59e0b"; accentFg = "#140e02"
        } else if (name === "crimson") {
            bgVoid = "#110d0f"; bgSurface = "#181215"; bgCard = "#1f171b"; bgElevated = "#271e23"
            accent = "#ef4444"; accentSoft = "#22ef4444"; accentBorder = "#66ef4444"; accentFg = "#ffffff"
        } else if (name === "teal") {
            bgVoid = "#0a1011"; bgSurface = "#0f1719"; bgCard = "#141e21"; bgElevated = "#1a272b"
            accent = "#14b8a6"; accentSoft = "#2214b8a6"; accentBorder = "#6614b8a6"; accentFg = "#041413"
        } else {
            bgVoid = "#0c0e12"; bgSurface = "#12151b"; bgCard = "#171b23"; bgElevated = "#1d222c"
            accent = "#10b981"; accentSoft = "#2210b981"; accentBorder = "#6610b981"; accentFg = "#04140d"
        }
    }
}
