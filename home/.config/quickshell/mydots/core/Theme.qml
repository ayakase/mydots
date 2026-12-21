// Theme.qml — shared design tokens. Colours come from a palette
// (palettes/palettes.json or the derived custom palette). Colorway.qml loads
// one and calls apply(); every layout binds to these properties so any
// palette works with any bar/menu layout.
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
    property color sheen: "#33ffffff"

    // window borders (applied live to Hyprland)
    property color winBorderA: "#c6a0f6"
    property color winBorderB: "#8bd5ca"
    property color winBorderInactive: "#6e738d"

    // type (layout-independent)
    property string font: "JetBrainsMono Nerd Font"

    readonly property var colorKeys: [
        "bg", "surface", "chip", "fg", "muted", "dim", "accent", "teal",
        "green", "yellow", "red", "on", "line", "accentSoft", "cardTop",
        "cardBottom", "overlay", "lockBg", "lockTop", "lockBottom", "gloss",
        "sheen", "winBorderA", "winBorderB", "winBorderInactive"
    ]

    function apply(o) {
        if (!o) return
        for (let i = 0; i < root.colorKeys.length; ++i) {
            const k = root.colorKeys[i]
            if (o[k] !== undefined) root[k] = o[k]
        }
    }

    // ── colour helpers (pure) ──────────────────────────────────────────
    function _h(v) {
        const s = Math.round(Math.max(0, Math.min(255, v))).toString(16)
        return s.length < 2 ? "0" + s : s
    }

    function hexOf(c) {
        const r = _h(c.r * 255), g = _h(c.g * 255), b = _h(c.b * 255)
        if (c.a < 0.995) return "#" + _h(c.a * 255) + r + g + b
        return "#" + r + g + b
    }

    function hex6(c) {
        return "#" + _h(c.r * 255) + _h(c.g * 255) + _h(c.b * 255)
    }

    // rrggbbaa for Hyprland's rgba(...) syntax
    function rgba8(c) {
        return _h(c.r * 255) + _h(c.g * 255) + _h(c.b * 255) + _h(c.a * 255)
    }

    function _c(v) {
        return typeof v === "string" ? Qt.color(v) : v
    }

    function alpha(c, a) {
        const col = root._c(c)
        return Qt.rgba(col.r, col.g, col.b, a)
    }

    // gradient stops take an explicit opaque colour: some Qt versions
    // interpolate QColor property bindings with a stray alpha otherwise
    function solid(c) {
        const col = root._c(c)
        return Qt.rgba(col.r, col.g, col.b, 1)
    }

    function mix(a, b, t) {
        const ca = root._c(a)
        const cb = root._c(b)
        return Qt.rgba(ca.r + (cb.r - ca.r) * t,
                       ca.g + (cb.g - ca.g) * t,
                       ca.b + (cb.b - ca.b) * t, 1)
    }

    function luminance(c) {
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    // Fill in companion tokens so a hand-picked colour stays coherent across
    // cards, borders, lock screen and window decorations.
    function derive(p) {
        const bg = Qt.color(p.bg)
        const surface = Qt.color(p.surface)
        const fg = Qt.color(p.fg)
        const accent = Qt.color(p.accent)
        const light = root.luminance(bg) > 0.5

        p.chip = root.hexOf(root.alpha(accent, light ? 0.12 : 0.10))
        p.accentSoft = root.hexOf(root.alpha(accent, 0.45))
        p.line = root.hexOf(root.alpha(fg, 0.12))
        p.on = root.luminance(accent) > 0.58 ? "#16161e" : "#ffffff"
        p.cardTop = p.surface
        p.cardBottom = light
            ? root.hexOf(root.mix(surface, accent, 0.20))
            : root.hexOf(root.mix(surface, "#000000", 0.35))
        p.overlay = light ? "#73081018" : "#8c000000"
        p.lockBg = p.bg
        p.lockTop = p.surface
        p.lockBottom = p.cardBottom
        p.gloss = light ? "#99ffffff" : "#33ffffff"
        p.sheen = light ? "#ccffffff" : "#33ffffff"
        return p
    }
}
