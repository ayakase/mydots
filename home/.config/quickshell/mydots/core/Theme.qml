// Theme.qml — shared design tokens. ActiveTheme loads these from
// themes/<name>/theme.json and calls apply(); every component binds to
// these properties so switching theme updates the whole shell live.
pragma Singleton
import QtQuick

QtObject {
    id: root

    // palette
    property color bg: "#16161e"
    property color surface: "#1e1e29"
    property color chip: "#0fffffff"
    property color fg: "#cdd6f4"
    property color muted: "#7f849c"
    property color dim: "#6e738d"
    property color accent: "#c6a0f6"
    property color teal: "#8bd5ca"
    property color green: "#a6da95"
    property color yellow: "#eed49f"
    property color red: "#ed8796"
    property color on: "#16161e"
    property color line: "#14ffffff"
    property color accentSoft: "#73c6a0f6"

    // card / overlay / lock
    property color cardTop: "#1e1e29"
    property color cardBottom: "#121219"
    property color overlay: "#8c000000"
    property color lockBg: "#0f0f17"
    property color lockTop: "#1b1b29"
    property color lockBottom: "#0b0b12"
    property color gloss: "#33ffffff"

    // type + bar
    property string font: "JetBrainsMono Nerd Font"
    property int barHeight: 38

    readonly property var colorKeys: [
        "bg", "surface", "chip", "fg", "muted", "dim", "accent", "teal",
        "green", "yellow", "red", "on", "line", "accentSoft", "cardTop",
        "cardBottom", "overlay", "lockBg", "lockTop", "lockBottom", "gloss"
    ]

    function apply(o) {
        if (!o) return
        for (let i = 0; i < root.colorKeys.length; ++i) {
            const k = root.colorKeys[i]
            if (o[k] !== undefined) root[k] = o[k]
        }
        if (o.font !== undefined) root.font = o.font
        if (o.barHeight !== undefined) root.barHeight = o.barHeight
    }
}
