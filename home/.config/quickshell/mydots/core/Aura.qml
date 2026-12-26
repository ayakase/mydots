// Aura.qml — ASUS Aura keyboard lighting state for the Super+U System tab.
//
// State comes from asusd's D-Bus Aura interface (via scripts/aura.py) and
// changes are applied through asusctl, so the shell and asusd stay in sync.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/aura.py")
        .toString().replace("file://", "")

    property bool available: false
    property bool loaded: false
    property int mode: 0
    property string modeKey: "static"
    property string colour1: "#ffffff"
    property string colour2: "#000000"
    property string speed: "med"
    property string direction: "right"
    property var supportedModes: [0, 1, 2, 3, 10]

    readonly property var palette: [
        "#ff3b30", "#ff8a3d", "#ffd23f", "#8fd14f", "#34c759",
        "#2fc9bd", "#00c7ff", "#009fdb", "#5f7fe8", "#9a7dff",
        "#c6a0f6", "#ff5fa2", "#ffffff", "#000000"
    ]
    readonly property var modeOptions: [
        { id: 0, key: "static", label: "Static" },
        { id: 1, key: "breathe", label: "Breathe" },
        { id: 2, key: "cycle", label: "Cycle" },
        { id: 3, key: "wave", label: "Wave" },
        { id: 10, key: "pulse", label: "Pulse" }
    ]
    readonly property var speedOptions: [
        { key: "low", label: "Slow" },
        { key: "med", label: "Med" },
        { key: "high", label: "Fast" }
    ]
    readonly property var directionOptions: [
        { key: "up", label: "Up" },
        { key: "down", label: "Down" },
        { key: "left", label: "Left" },
        { key: "right", label: "Right" }
    ]
    readonly property var modes: root.modeOptions.filter(
        m => root.supportedModes.indexOf(m.id) >= 0)
    readonly property var swatches: {
        const out = root.palette.slice()
        const c = String(root.colour1 || "").toLowerCase()
        if (c !== "" && out.indexOf(c) < 0) out.unshift(c)
        return out
    }
    readonly property var swatches2: {
        const out = root.palette.slice()
        const c = String(root.colour2 || "").toLowerCase()
        if (c !== "" && out.indexOf(c) < 0) out.unshift(c)
        return out
    }
    readonly property bool usesColour: root.modeKey === "static"
        || root.modeKey === "breathe" || root.modeKey === "pulse"
    readonly property bool usesColour2: root.modeKey === "breathe"
    readonly property bool usesSpeed: root.modeKey === "cycle"
        || root.modeKey === "wave"
    readonly property bool usesDirection: root.modeKey === "wave"
    readonly property string modeLabel: {
        const m = root.modeOptions.find(x => x.id === root.mode)
        return m ? m.label : ""
    }
    readonly property string speedLabel: {
        const s = root.speedOptions.find(x => x.key === root.speed)
        return s ? s.label : ""
    }
    readonly property string directionLabel: {
        const d = root.directionOptions.find(x => x.key === root.direction)
        return d ? d.label : ""
    }

    property bool refreshQueued: false
    property bool applyQueued: false
    property var pendingStatus: null

    function applyStatus(s, fromApply) {
        if (!s || s.available !== true) {
            if (!fromApply) root.available = false
            return
        }
        root.available = true
        if (s.supportedModes && s.supportedModes.length > 0)
            root.supportedModes = s.supportedModes
        const nextMode = Number(s.mode)
        if (!isNaN(nextMode)) root.mode = nextMode
        if (s.modeKey) root.modeKey = s.modeKey
        if (!fromApply || root.usesColour) {
            if (s.colour1) root.colour1 = String(s.colour1).toLowerCase()
        }
        if (!fromApply || root.usesColour2) {
            if (s.colour2) root.colour2 = String(s.colour2).toLowerCase()
        }
        if (!fromApply || root.usesSpeed) {
            if (s.speed) root.speed = s.speed
        }
        if (!fromApply || root.usesDirection) {
            if (s.direction) root.direction = s.direction
        }
    }

    function refresh() {
        if (root.statusProc.running || root.applyProc.running) {
            root.refreshQueued = true
            return
        }
        root.statusProc.command = ["python3", root.scriptPath, "status"]
        root.statusProc.running = true
    }

    function scheduleApply() {
        if (root.applyTimer.running) root.applyTimer.restart()
        else root.applyTimer.start()
    }

    function flushApply() {
        if (!root.available) return
        if (root.applyProc.running) {
            root.applyQueued = true
            return
        }
        root.applyProc.command = [
            "python3", root.scriptPath, "apply",
            String(root.mode),
            root.colour1.replace("#", ""),
            root.colour2.replace("#", ""),
            root.speed,
            root.direction
        ]
        root.applyProc.running = true
    }

    function setMode(id) {
        if (!root.available) return
        const m = root.modeOptions.find(x => x.id === id)
        if (!m || root.supportedModes.indexOf(id) < 0) return
        if (root.mode === id && root.modeKey === m.key) return
        root.mode = id
        root.modeKey = m.key
        root.scheduleApply()
    }

    function cycleMode(delta) {
        const list = root.modes
        if (list.length === 0) return
        let i = list.findIndex(x => x.id === root.mode)
        if (i < 0) i = 0
        i = ((i + delta) % list.length + list.length) % list.length
        root.setMode(list[i].id)
    }

    function setColour(hex) {
        if (!root.available) return
        const c = String(hex || "").toLowerCase()
        if (c === "" || c === root.colour1) return
        root.colour1 = c
        root.scheduleApply()
    }

    function setColour2(hex) {
        if (!root.available) return
        const c = String(hex || "").toLowerCase()
        if (c === "" || c === root.colour2) return
        root.colour2 = c
        root.scheduleApply()
    }

    function cycleColour(delta, second) {
        const list = second ? root.swatches2 : root.swatches
        if (list.length === 0) return
        const cur = String(second ? root.colour2 : root.colour1).toLowerCase()
        let i = list.findIndex(c => String(c).toLowerCase() === cur)
        if (i < 0) i = 0
        i = ((i + delta) % list.length + list.length) % list.length
        if (second) root.setColour2(list[i])
        else root.setColour(list[i])
    }

    function setSpeed(key) {
        if (!root.available || root.speed === key) return
        if (!root.speedOptions.find(x => x.key === key)) return
        root.speed = key
        root.scheduleApply()
    }

    function cycleSpeed(delta) {
        const list = root.speedOptions
        if (list.length === 0) return
        let i = list.findIndex(x => x.key === root.speed)
        if (i < 0) i = 0
        i = ((i + delta) % list.length + list.length) % list.length
        root.setSpeed(list[i].key)
    }

    function setDirection(key) {
        if (!root.available || root.direction === key) return
        if (!root.directionOptions.find(x => x.key === key)) return
        root.direction = key
        root.scheduleApply()
    }

    function cycleDirection(delta) {
        const list = root.directionOptions
        if (list.length === 0) return
        let i = list.findIndex(x => x.key === root.direction)
        if (i < 0) i = 0
        i = ((i + delta) % list.length + list.length) % list.length
        root.setDirection(list[i].key)
    }

    property Timer applyTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: root.flushApply()
    }

    property Process statusProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                let s = null
                try { s = JSON.parse(this.text.trim()) } catch (e) { s = null }
                root.applyStatus(s, false)
                root.loaded = true
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (root.refreshQueued) {
                root.refreshQueued = false
                root.refresh()
            }
        }
    }

    property Process applyProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                let s = null
                try { s = JSON.parse(this.text.trim()) } catch (e) { s = null }
                root.pendingStatus = s
            }
        }
        onExited: (exitCode, exitStatus) => {
            const s = root.pendingStatus
            root.pendingStatus = null
            if (root.applyQueued) {
                root.applyQueued = false
                root.flushApply()
            } else if (s && s.ok === false) {
                root.refresh()
            } else if (s) {
                root.applyStatus(s, true)
            }
            if (root.refreshQueued) {
                root.refreshQueued = false
                root.refresh()
            }
        }
    }

    Component.onCompleted: root.refresh()
}
