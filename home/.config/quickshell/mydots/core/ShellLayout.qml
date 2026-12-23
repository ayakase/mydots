// ShellLayout.qml — owns the shape of the shell: which bar, launcher, power menu
// and clipboard/keys card are used. Independent of the colour palette, so any
// palette can be combined with any layouts. Saved to
// $XDG_STATE_HOME/mydots/layouts.json.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME")
        || (Quickshell.env("HOME") + "/.local/state")) + "/mydots"

    readonly property var barOptions: [
        { id: "islands", label: "Pill islands", desc: "separate pills · morphing panels" },
        { id: "glass", label: "Glass band", desc: "one continuous bar · dropdowns" },
        { id: "scoop", label: "Unified band", desc: "waybar sections · attached rounded panels" },
        { id: "notch", label: "Notch", desc: "three hanging segments" }
    ]

    readonly property var launcherOptions: [
        { id: "dial", label: "Radial dial", desc: "ring of apps" },
        { id: "grid", label: "Grid", desc: "4×4 tile grid" },
        { id: "list", label: "Vertical list", desc: "one app per row" }
    ]

    readonly property var powerOptions: [
        { id: "tiles", label: "Tiles", desc: "horizontal row of tiles" },
        { id: "orb", label: "Orbs", desc: "round bubbles" },
        { id: "list", label: "List", desc: "vertical list" }
    ]

    readonly property var menuOptions: [
        { id: "solid", label: "Solid card", desc: "flat themed card" },
        { id: "glass", label: "Glass card", desc: "translucent card" },
        { id: "petal", label: "Petal card", desc: "soft rounded washi card" }
    ]

    property string bar: "islands"
    property string launcher: "dial"
    property string power: "tiles"
    property string menu: "solid"

    // transient preview overrides: used while the pointer rests on a layout
    // option so the real bar / launcher / power menu / card is shown
    property string previewBar: ""
    property string previewLauncher: ""
    property string previewPower: ""
    property string previewMenu: ""

    readonly property string activeBar: previewBar !== "" ? previewBar : bar
    readonly property string activeLauncher: previewLauncher !== "" ? previewLauncher : launcher
    readonly property string activePower: previewPower !== "" ? previewPower : power
    readonly property string activeMenu: previewMenu !== "" ? previewMenu : menu

    property bool ready: false

    // top bar height including its own margin, for notifications and drop
    // panels that are positioned relative to the bar
    readonly property int barInset: root.bar === "glass" ? 40 : 42
    readonly property int barHeight: 40

    function barLabel() { return root.labelOf(root.barOptions, root.bar) }
    function launcherLabel() { return root.labelOf(root.launcherOptions, root.launcher) }
    function powerLabel() { return root.labelOf(root.powerOptions, root.power) }
    function menuLabel() { return root.labelOf(root.menuOptions, root.menu) }

    function labelOf(list, id) {
        const it = list.find(o => o.id === id)
        return it ? it.label : id
    }

    function validOption(part, id) {
        const lists = {
            "bar": root.barOptions,
            "launcher": root.launcherOptions,
            "power": root.powerOptions,
            "menu": root.menuOptions
        }
        const list = lists[part]
        return !!list && !!list.find(o => o.id === id)
    }

    function previewPart(part, id) {
        if (!root.validOption(part, id)) return
        if (part === "bar" && root.activeBar !== id) Panels.close()
        if (part === "bar") root.previewBar = id
        else if (part === "launcher") root.previewLauncher = id
        else if (part === "power") root.previewPower = id
        else if (part === "menu") root.previewMenu = id
    }

    function clearPreview(part) {
        if (part === "bar") {
            if (root.previewBar !== "") Panels.close()
            root.previewBar = ""
        } else if (part === "launcher") root.previewLauncher = ""
        else if (part === "power") root.previewPower = ""
        else if (part === "menu") root.previewMenu = ""
    }

    function clearAllPreviews() {
        if (root.previewBar !== "") Panels.close()
        root.previewBar = ""
        root.previewLauncher = ""
        root.previewPower = ""
        root.previewMenu = ""
    }

    function setPart(part, id) {
        const lists = {
            "bar": root.barOptions,
            "launcher": root.launcherOptions,
            "power": root.powerOptions,
            "menu": root.menuOptions
        }
        const list = lists[part]
        if (!list || !list.find(o => o.id === id)) return false
        root.clearPreview(part)
        if (part === "bar" && root.bar === id) return true
        if (part === "launcher" && root.launcher === id) return true
        if (part === "power" && root.power === id) return true
        if (part === "menu" && root.menu === id) return true
        if (part === "bar") {
            Panels.close()
            root.bar = id
        } else if (part === "launcher") {
            root.launcher = id
        } else if (part === "power") {
            root.power = id
        } else if (part === "menu") {
            root.menu = id
        }
        root.save()
        return true
    }

    // map an old theme name onto a matching set of layouts
    function setPreset(name) {
        if (name === "aero") {
            root.bar = "glass"
            root.launcher = "grid"
            root.power = "orb"
            root.menu = "glass"
        } else if (name === "sakura") {
            root.bar = "notch"
            root.launcher = "list"
            root.power = "list"
            root.menu = "petal"
        } else if (name === "scifi") {
            root.bar = "islands"
            root.launcher = "dial"
            root.power = "tiles"
            root.menu = "solid"
        }
        root.save()
    }

    function describe() {
        return root.barLabel() + " · " + root.launcherLabel() + " · "
            + root.powerLabel() + " · " + root.menuLabel()
    }

    function save() {
        const text = JSON.stringify({
            "bar": root.bar,
            "launcher": root.launcher,
            "power": root.power,
            "menu": root.menu
        })
        saveProc.command = ["sh", "-c",
            "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/mydots\"; mkdir -p \"$d\" && printf '%s' \"$1\" > \"$d/layouts.json\"",
            "sh", text]
        saveProc.running = true
    }

    property Process loadProc: Process {
        command: ["sh", "-c",
            "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/mydots\"; cat \"$d/layouts.json\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = this.text.trim()
                let s = null
                try {
                    s = JSON.parse(text)
                } catch (e) {
                    s = null
                }
                if (s) {
                    const ok = (list, v) => !!list.find(o => o.id === v)
                    if (ok(root.barOptions, s.bar)) root.bar = s.bar
                    if (ok(root.launcherOptions, s.launcher)) root.launcher = s.launcher
                    if (ok(root.powerOptions, s.power)) root.power = s.power
                    if (ok(root.menuOptions, s.menu)) root.menu = s.menu
                }
                root.ready = true
            }
        }
    }

    property Process saveProc: Process { command: [] }

    Component.onCompleted: loadProc.running = true
}
