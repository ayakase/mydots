// Colorway.qml — owns the colour palette. Presets live in
// palettes/palettes.json; "custom" is a free base + accent pick that gets
// derived into a full token set. The choice is saved to
// $XDG_STATE_HOME/mydots/palette.json and applied to Hyprland window borders
// and kitty as well as the shell.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string confDir: (Quickshell.env("XDG_CONFIG_HOME")
        || (Quickshell.env("HOME") + "/.config")) + "/quickshell/mydots"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME")
        || (Quickshell.env("HOME") + "/.local/state")) + "/mydots"
    readonly property string kittyPath: (Quickshell.env("XDG_CONFIG_HOME")
        || (Quickshell.env("HOME") + "/.config")) + "/kitty/palette.conf"

    property var presets: []
    property string id: ""
    property var custom: ({ "base": "dark", "accent": "#c6a0f6" })
    property bool ready: false

    readonly property var accentSwatches: [
        "#e86a92", "#f08a5d", "#e6b45f", "#8fd14f",
        "#57b134", "#2fc9bd", "#009fdb", "#5f7fe8",
        "#9a7dff", "#c6a0f6", "#c4529b", "#6b7280"
    ]

    readonly property var current: {
        if (root.id === "custom") return root.customTokens()
        return root.presets.find(p => p.id === root.id) || null
    }

    readonly property string currentLabel:
        root.id === "custom" ? "Custom" : (root.current ? root.current.label : "")

    // ── custom palette derivation ────────────────────────────────────────
    function customTokens() {
        return root.customTokensFor(root.custom.base, root.custom.accent)
    }

    function customTokensFor(base, accentHex) {
        const dark = base !== "light"
        const accent = Qt.color(accentHex || "#c6a0f6")
        const bg = dark ? Qt.color("#101019") : Qt.color("#f7f7fb")
        const surface = dark ? Qt.color("#1a1a25") : Qt.color("#ffffff")
        const fg = dark ? Qt.color("#e5e8f2") : Qt.color("#22252e")
        return Theme.derive({
            "bg": Theme.hex6(bg),
            "surface": Theme.hex6(surface),
            "fg": Theme.hex6(fg),
            "muted": Theme.hex6(Theme.mix(fg, bg, 0.45)),
            "dim": Theme.hex6(Theme.mix(fg, bg, 0.62)),
            "accent": Theme.hex6(accent),
            "teal": Theme.hex6(Theme.mix(accent, Qt.color("#37c9b6"), 0.60)),
            "green": Theme.hex6(Theme.mix(accent, Qt.color("#6cc46a"), 0.55)),
            "yellow": dark ? "#eed49f" : "#c89020",
            "red": Theme.hex6(Theme.mix(accent, Qt.color("#e05a6d"), 0.55)),
            "winBorderA": Theme.hex6(accent),
            "winBorderB": Theme.hex6(Theme.mix(accent, Qt.color("#37c9b6"), 0.60)),
            "winBorderInactive": Theme.hex6(Theme.mix(fg, bg, 0.55))
        })
    }

    // ── apply ────────────────────────────────────────────────────────────
    function applyId(next) {
        const p = root.presets.find(x => x.id === next)
        if (!p) return false
        root.id = p.id
        Theme.apply(Theme.derive(Object.assign({}, p)))
        root.save()
        root.applySystem()
        return true
    }

    function applyCustom(base, accent) {
        root.custom = ({ "base": base || root.custom.base, "accent": accent || root.custom.accent })
        root.id = "custom"
        Theme.apply(root.customTokens())
        root.save()
        root.applySystem()
    }

    // live preview: apply the tokens only; nothing is saved and the window
    // borders / kitty keep the committed palette until the choice is committed
    function previewId(id) {
        const p = root.presets.find(x => x.id === id)
        if (p) Theme.apply(Theme.derive(Object.assign({}, p)))
    }

    function previewCustom(base, accent) {
        Theme.apply(Theme.derive(root.customTokensFor(base, accent)))
    }

    function reapply() {
        if (root.id === "custom") root.previewCustom(root.custom.base, root.custom.accent)
        else root.previewId(root.id)
    }

    function next() {
        const ids = root.presets.map(p => p.id).concat(["custom"])
        const i = ids.indexOf(root.id)
        const n = ids[(i + 1) % ids.length]
        if (n === "custom") root.applyCustom(root.custom.base, root.custom.accent)
        else root.applyId(n)
    }

    function prev() {
        const ids = root.presets.map(p => p.id).concat(["custom"])
        const i = ids.indexOf(root.id)
        const n = ids[(i - 1 + ids.length) % ids.length]
        if (n === "custom") root.applyCustom(root.custom.base, root.custom.accent)
        else root.applyId(n)
    }

    function save() {
        const text = JSON.stringify({ "id": root.id, "custom": root.custom })
        saveProc.command = ["sh", "-c",
            "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/mydots\"; mkdir -p \"$d\" && printf '%s' \"$1\" > \"$d/palette.json\"",
            "sh", text]
        saveProc.running = true
    }

    // ── system-wide colours (hyprland borders + kitty) ───────────────────
    function hyprScript() {
        const a = Theme.rgba8(Theme.winBorderA)
        const b = Theme.rgba8(Theme.winBorderB)
        const i = Theme.rgba8(Theme.winBorderInactive)
        const active = '{ colors = { "rgba(' + a + ')", "rgba(' + b + ')" }, angle = 45 }'
        const inactive = '{ colors = { "rgba(' + i + ')", "rgba(' + i + ')" }, angle = 45 }'
        return 'hl.config({ general = { col = { active_border = ' + active
            + ', inactive_border = ' + inactive + ' } }, group = { col = { border_active = '
            + active + ', border_inactive = ' + inactive + ', border_locked_active = '
            + active + ', border_locked_inactive = ' + inactive + ' } } })'
    }

    function kittyConf() {
        const bg = Theme.bg
        const fg = Theme.fg
        const c = (x) => Theme.hex6(x)
        const lines = [
            "# generated by mydots — palette: " + (root.id || "custom"),
            "foreground " + c(fg),
            "background " + c(bg),
            "cursor " + c(Theme.accent),
            "cursor_text_color " + c(bg),
            "selection_background " + c(Theme.accent),
            "selection_foreground " + c(Theme.on),
            "url_color " + c(Theme.teal),
            "active_border_color " + c(Theme.winBorderA),
            "inactive_border_color " + c(Theme.winBorderInactive),
            "bell_border_color " + c(Theme.red),
            "tab_bar_background " + c(Theme.cardBottom),
            "active_tab_background " + c(Theme.accent),
            "active_tab_foreground " + c(Theme.on),
            "inactive_tab_background " + c(Theme.cardBottom),
            "inactive_tab_foreground " + c(Theme.muted),
            "color0 " + c(Theme.mix(bg, fg, 0.16)),
            "color8 " + c(Theme.muted),
            "color1 " + c(Theme.red),
            "color9 " + c(Theme.mix(Theme.red, Theme.fg, 0.20)),
            "color2 " + c(Theme.green),
            "color10 " + c(Theme.mix(Theme.green, Theme.fg, 0.20)),
            "color3 " + c(Theme.yellow),
            "color11 " + c(Theme.mix(Theme.yellow, Theme.fg, 0.20)),
            "color4 " + c(Theme.accent),
            "color12 " + c(Theme.mix(Theme.accent, Theme.fg, 0.20)),
            "color5 " + c(Theme.mix(Theme.accent, Theme.red, 0.45)),
            "color13 " + c(Theme.mix(Theme.accent, Theme.red, 0.25)),
            "color6 " + c(Theme.teal),
            "color14 " + c(Theme.mix(Theme.teal, Theme.fg, 0.20)),
            "color7 " + c(Theme.mix(fg, bg, 0.10)),
            "color15 " + c(fg)
        ]
        return lines.join("\n") + "\n"
    }

    function applySystem() {
        if (!root.ready) return
        hyprProc.command = ["hyprctl", "eval", root.hyprScript()]
        hyprProc.running = true
        kittyWrite.command = ["sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\" && printf '%s' \"$1\" > \"$2\"",
            "sh", root.kittyConf(), root.kittyPath]
        kittyWrite.running = true
        kittyReload.command = ["sh", "-c", "pkill -USR1 -x kitty 2>/dev/null || true"]
        kittyReload.running = true
    }

    // ── load ─────────────────────────────────────────────────────────────
    property Process presetsProc: Process {
        command: ["cat", root.confDir + "/palettes/palettes.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data = null
                try {
                    data = JSON.parse(this.text)
                } catch (e) {
                    data = null
                }
                root.presets = (data && data.palettes) ? data.palettes : []
                root.stateProc.running = true
            }
        }
    }

    property Process stateProc: Process {
        command: ["sh", "-c",
            "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/mydots\"; cat \"$d/palette.json\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = this.text.trim()
                if (text === "") {
                    legacyProc.running = true
                    return
                }
                let s = null
                try {
                    s = JSON.parse(text)
                } catch (e) {
                    s = null
                }
                if (s && s.custom) {
                    root.custom = {
                        "base": s.custom.base === "light" ? "light" : "dark",
                        "accent": s.custom.accent || root.custom.accent
                    }
                }
                if (s && s.id === "custom") {
                    root.applyCustom(root.custom.base, root.custom.accent)
                } else if (!s || !root.applyId(s.id)) {
                    root.applyId("scifi")
                }
                root.ready = true
                root.applySystem()
            }
        }
    }

    // one-time migration from the old theme files
    property Process legacyProc: Process {
        command: ["sh", "-c",
            "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/mydots\"; cat \"$d/theme\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = this.text.trim()
                const ok = root.applyId(t)
                if (!ok) root.applyId("scifi")
                ShellLayout.setPreset(t)
                root.ready = true
            }
        }
    }

    property Process saveProc: Process { command: [] }

    property Process hyprProc: Process { command: [] }

    property Process kittyWrite: Process { command: [] }

    property Process kittyReload: Process { command: [] }

    Component.onCompleted: presetsProc.running = true
}
