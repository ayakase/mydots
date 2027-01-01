// ShellLayout.qml — owns the shape of the shell: which bar, launcher, power menu
// and clipboard/keys card are used. Independent of the colour palette, so any
// palette can be combined with any layouts. Saved to
// $XDG_STATE_HOME/mydots/mydots.db (`layouts` key, via scripts/state.py).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

QtObject {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/state.py")
        .toString().replace("file://", "")

    readonly property var barOptions: [
        { id: "main", label: "Main" },
        { id: "pills", label: "Pills" }
    ]

    readonly property var launcherOptions: [
        { id: "dial", label: "Dial" },
        { id: "grid", label: "Grid" }
    ]

    readonly property var powerOptions: [
        { id: "tiles", label: "Tiles" },
        { id: "circles", label: "Circles" },
        { id: "list", label: "List" }
    ]

    readonly property var menuOptions: [
        { id: "dock", label: "Dock" }
    ]

    property string bar: "main"
    property string launcher: "dial"
    property string power: "tiles"
    property string menu: "dock"

    readonly property string activeBar: bar
    readonly property string activeLauncher: launcher
    readonly property string activePower: power
    readonly property string activeMenu: menu

    property bool ready: false

    // The active code-defined bar reports its band height when mounted.
    // `barInset` is the exclusive zone reserved for the bar, `barHeight` the
    // visual band height.
    property int barHeight: 43
    readonly property int barInset: root.barHeight
    // where tiled windows begin: bar exclusive zone + gaps_out (8) +
    // border_size (2). Overlays align their top edge to this.
    readonly property int windowTop: root.barInset + 10

    // Caelestia-style frame: persistent left vertical bar merged with a thin
    // right/bottom border and rounded inner corners. Panels open inside it.
    readonly property int railInset: 0
    readonly property int railWidth: 48
    readonly property int railBorder: 10
    // Nested corner formula: outerRadius = innerRadius + gap.
    // The tiled windows use Hyprland decoration:rounding = 10 and sit
    // railBorder (10 = gaps_out 8 + border_size 2) away from the frame, so
    // the frame cut-out corners are 10 + 10 = 20 instead of 25.
    readonly property int windowRounding: 10
    readonly property int railCorner: root.windowRounding + root.railBorder
    readonly property int railGap: 0
    readonly property int railContentX: root.railWidth

    // Vertical anchor (icon centre) of the rail button currently hovered /
    // triggered. Panels align to this icon instead of the top bar.
    property real railAnchorY: 186

    property NumberAnimation railAnchorAnim: NumberAnimation {
        target: root
        property: "railAnchorY"
        duration: Motion.spatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.spatialCurve
    }

    function setRailAnchor(y, instant) {
        const n = Number(y)
        if (!isFinite(n) || n <= 0) return
        root.railAnchorAnim.stop()
        if (instant === true || Motion.reduced) {
            root.railAnchorY = n
            return
        }
        if (Math.abs(root.railAnchorY - n) < 0.001) return
        root.railAnchorAnim.from = root.railAnchorY
        root.railAnchorAnim.to = n
        root.railAnchorAnim.restart()
    }

    // Shared displayed panel width. Every rail panel card binds to this so
    // switching between panels of different widths morphs smoothly instead of
    // snapping, just like Caelestia's popout wrapper implicit size Behavior.
    property real railPanelWidth: 980

    property NumberAnimation railPanelWidthAnim: NumberAnimation {
        target: root
        property: "railPanelWidth"
        duration: Motion.spatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.spatialCurve
    }

    function setRailPanelWidth(w, instant) {
        const n = Number(w)
        if (!isFinite(n) || n <= 0) return
        root.railPanelWidthAnim.stop()
        if (instant === true || Motion.reduced) {
            root.railPanelWidth = n
            return
        }
        if (Math.abs(root.railPanelWidth - n) < 0.001) return
        root.railPanelWidthAnim.from = root.railPanelWidth
        root.railPanelWidthAnim.to = n
        root.railPanelWidthAnim.restart()
    }

    // true when the active bar paints an opaque full-width top surface; the
    // frame joins that top edge seamlessly and draws the border on the rest.
    property bool barSurface: true

    function setBarSurface(on) {
        const b = !!on
        if (b !== root.barSurface) root.barSurface = b
    }

    function setBarHeight(h) {
        const n = Math.round(Number(h))
        if (!isFinite(n) || n < 20 || n > 120) return
        if (n !== root.barHeight) root.barHeight = n
    }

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

    function setPart(part, id) {
        const lists = {
            "bar": root.barOptions,
            "launcher": root.launcherOptions,
            "power": root.powerOptions,
            "menu": root.menuOptions
        }
        const list = lists[part]
        if (!list || !list.find(o => o.id === id)) return false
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
        saveProc.command = ["python3", root.scriptPath, "set", "layouts", text]
        saveProc.running = true
    }

    property Process loadProc: Process {
        command: ["python3", root.scriptPath, "get", "layouts"]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = this.text.trim()
                let s = null
                try {
                    s = JSON.parse(text)
                } catch (e) {
                    s = null
                }
                let migrate = false
                if (s) {
                    const ok = (list, v) => !!list.find(o => o.id === v)
                    if (ok(root.barOptions, s.bar)) root.bar = s.bar
                    else migrate = true
                    if (ok(root.launcherOptions, s.launcher)) root.launcher = s.launcher
                    else migrate = true
                    if (ok(root.powerOptions, s.power)) root.power = s.power
                    else migrate = true
                    if (ok(root.menuOptions, s.menu)) root.menu = s.menu
                    else migrate = true
                }
                root.ready = true
                if (migrate) root.save()
            }
        }
    }

    property Process saveProc: Process { command: [] }

    Component.onCompleted: loadProc.running = true
}
