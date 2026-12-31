// SystemSettings.qml — persisted system tweaks for the quick settings panel.
//
// Pointer settings (mouse / touchpad speed, touchpad scroll + toggles) live in
// $XDG_STATE_HOME/mydots/mydots.db (`system` key) and are pushed to the compositor
// through `hyprctl eval` (global input sensitivity, a per-device touchpad
// sensitivity override, scroll_factor and touchpad switches).
//
// Hardware controls (screen / keyboard backlight, PipeWire volume + mic) are
// not stored here: brightnessctl and wpctl own the real state and SystemStats
// polls it. Writes are throttled so dragging a slider does not spawn a process
// for every pixel.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/state.py")
        .toString().replace("file://", "")

    // ── persisted pointer settings ───────────────────────────────────
    // Hyprland input:sensitivity is [-1..1]; 0 keeps the default speed. The
    // UI shows (1 + sensitivity)×. Default slightly faster for this panel.
    property real mouseSpeed: 0.30
    property real touchpadSpeed: 0.0      // device:<touchpad>:sensitivity
    property real touchpadScroll: 1.0     // input:touchpad:scroll_factor
    property bool touchpadNatural: true
    property bool touchpadTap: true

    property string touchpadName: ""
    readonly property bool touchpadAvailable: root.touchpadName !== ""

    property bool ready: false
    property bool loaded: false
    property bool devicesProbed: false

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function roundTo(v, step) { return Number((Math.round(v / step) * step).toFixed(4)) }
    function asBool(v) { return v === true || v === 1 || v === "1" || v === "true" || v === "on" }

    function maybeReady() {
        if (root.ready || !root.loaded || !root.devicesProbed) return
        root.ready = true
        root.applyPointer()
    }

    // ── pointer setters (live apply + save) ──────────────────────────
    function setMouseSpeed(v) {
        const x = Number(v)
        if (!isFinite(x)) return
        const n = root.clamp(root.roundTo(x, 0.05), -0.5, 1.0)
        if (n === root.mouseSpeed) return
        root.mouseSpeed = n
        root.applyPointer()
        root.save()
    }

    function setTouchpadSpeed(v) {
        const x = Number(v)
        if (!isFinite(x)) return
        const n = root.clamp(root.roundTo(x, 0.05), -0.5, 1.0)
        if (n === root.touchpadSpeed) return
        root.touchpadSpeed = n
        root.applyPointer()
        root.save()
    }

    function setTouchpadScroll(v) {
        const x = Number(v)
        if (!isFinite(x)) return
        const n = root.clamp(root.roundTo(x, 0.1), 0.2, 3.0)
        if (n === root.touchpadScroll) return
        root.touchpadScroll = n
        root.applyPointer()
        root.save()
    }

    function setTouchpadNatural(on) {
        const v = root.asBool(on)
        if (v === root.touchpadNatural) return
        root.touchpadNatural = v
        root.applyPointer()
        root.save()
    }

    function setTouchpadTap(on) {
        const v = root.asBool(on)
        if (v === root.touchpadTap) return
        root.touchpadTap = v
        root.applyPointer()
        root.save()
    }

    // ── Hyprland application ─────────────────────────────────────────
    function applyPointer() {
        if (!root.ready) return
        if (!applyTimer.running) applyTimer.start()
    }

    function pointerScript() {
        let lua = "hl.config({ input = { sensitivity = " + root.mouseSpeed.toFixed(2)
            + ", touchpad = { scroll_factor = " + root.touchpadScroll.toFixed(2)
            + ", natural_scroll = " + (root.touchpadNatural ? "true" : "false")
            + ", tap_to_click = " + (root.touchpadTap ? "true" : "false")
            + " } } })"
        if (root.touchpadName !== "") {
            // Global accel_profile is "flat" (for the mouse), which makes a
            // touchpad crawl even at sensitivity 1.0. Give the touchpad its
            // own adaptive acceleration curve so the speed slider works.
            lua += " hl.device({ name = " + JSON.stringify(root.touchpadName)
                + ", sensitivity = " + root.touchpadSpeed.toFixed(2)
                + ", accel_profile = \"adaptive\" })"
        }
        return lua
    }

    function pushPointer() {
        if (!root.ready) return
        if (hyprProc.running) {
            if (!applyTimer.running) applyTimer.start()
            return
        }
        hyprProc.command = ["hyprctl", "eval", root.pointerScript()]
        hyprProc.running = true
    }

    // ── persistence ──────────────────────────────────────────────────
    function save() {
        if (!root.ready) return
        saveTimer.restart()
    }

    function writeState() {
        if (!root.ready) return
        if (saveProc.running) {
            saveTimer.restart()
            return
        }
        const text = JSON.stringify({
            "mouseSpeed": root.mouseSpeed,
            "touchpadSpeed": root.touchpadSpeed,
            "touchpadScroll": root.touchpadScroll,
            "touchpadNatural": root.touchpadNatural,
            "touchpadTap": root.touchpadTap
        })
        saveProc.command = ["python3", root.scriptPath, "set", "system", text]
        saveProc.running = true
    }

    // ── hardware: screen backlight ───────────────────────────────────
    property real pendingBacklight: -1

    function setBacklight(pct) {
        const x = Number(pct)
        if (!isFinite(x)) return
        root.pendingBacklight = Math.round(root.clamp(x, 1, 100))
        if (!backlightTimer.running) backlightTimer.start()
    }

    function flushBacklight() {
        if (root.pendingBacklight < 0) return
        if (backlightProc.running) {
            if (!backlightTimer.running) backlightTimer.start()
            return
        }
        const v = Math.round(root.pendingBacklight)
        root.pendingBacklight = -1
        backlightProc.command = ["brightnessctl", "set", v + "%"]
        backlightProc.running = true
    }

    // ── hardware: keyboard backlight ─────────────────────────────────
    property real pendingKbd: -1

    function setKbdBacklight(level) {
        const x = Number(level)
        if (!isFinite(x)) return
        root.pendingKbd = Math.round(root.clamp(x, 0, 99))
        if (!kbdTimer.running) kbdTimer.start()
    }

    function flushKbd() {
        if (root.pendingKbd < 0) return
        if (kbdProc.running) {
            if (!kbdTimer.running) kbdTimer.start()
            return
        }
        const v = Math.round(root.pendingKbd)
        root.pendingKbd = -1
        kbdProc.command = ["brightnessctl", "-d", "asus::kbd_backlight", "set", String(v)]
        kbdProc.running = true
    }

    // ── hardware: output volume / mute ───────────────────────────────
    property real pendingVolume: -1

    function setVolume(pct) {
        const x = Number(pct)
        if (!isFinite(x)) return
        root.pendingVolume = Math.round(root.clamp(x, 0, 100))
        if (!volumeTimer.running) volumeTimer.start()
    }

    function flushVolume() {
        if (root.pendingVolume < 0) return
        if (volumeProc.running) {
            if (!volumeTimer.running) volumeTimer.start()
            return
        }
        const v = Math.round(root.pendingVolume)
        root.pendingVolume = -1
        volumeProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v + "%"]
        volumeProc.running = true
    }

    function toggleMute() {
        if (muteProc.running) return
        muteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        muteProc.running = true
    }

    // ── hardware: microphone volume / mute ───────────────────────────
    property real pendingMic: -1

    function setMic(pct) {
        const x = Number(pct)
        if (!isFinite(x)) return
        root.pendingMic = Math.round(root.clamp(x, 0, 100))
        if (!micTimer.running) micTimer.start()
    }

    function flushMic() {
        if (root.pendingMic < 0) return
        if (micProc.running) {
            if (!micTimer.running) micTimer.start()
            return
        }
        const v = Math.round(root.pendingMic)
        root.pendingMic = -1
        micProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", v + "%"]
        micProc.running = true
    }

    function toggleMicMute() {
        if (micMuteProc.running) return
        micMuteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]
        micMuteProc.running = true
    }

    // ── load + probe ─────────────────────────────────────────────────
    property Process loadProc: Process {
        command: ["python3", root.scriptPath, "get", "system"]
        stdout: StdioCollector {
            onStreamFinished: {
                let s = null
                try { s = JSON.parse(this.text.trim()) } catch (e) { s = null }
                if (s && typeof s === "object") {
                    if (typeof s.mouseSpeed === "number")
                        root.mouseSpeed = root.clamp(root.roundTo(s.mouseSpeed, 0.05), -0.5, 1.0)
                    if (typeof s.touchpadSpeed === "number")
                        root.touchpadSpeed = root.clamp(root.roundTo(s.touchpadSpeed, 0.05), -0.5, 1.0)
                    if (typeof s.touchpadScroll === "number")
                        root.touchpadScroll = root.clamp(root.roundTo(s.touchpadScroll, 0.1), 0.2, 3.0)
                    if (typeof s.touchpadNatural === "boolean") root.touchpadNatural = s.touchpadNatural
                    if (typeof s.touchpadTap === "boolean") root.touchpadTap = s.touchpadTap
                }
                root.loaded = true
                root.maybeReady()
            }
        }
    }

    property Process devicesProc: Process {
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                let found = ""
                try {
                    const d = JSON.parse(this.text)
                    const mice = d.mice || []
                    for (let i = 0; i < mice.length; ++i) {
                        const n = String(mice[i].name || "")
                        if (/touchpad|trackpad/i.test(n)) { found = n; break }
                    }
                } catch (e) {
                    found = ""
                }
                root.touchpadName = found
                root.devicesProbed = true
                root.maybeReady()
            }
        }
    }

    property Timer applyTimer: Timer {
        interval: 40
        repeat: false
        onTriggered: root.pushPointer()
    }

    property Timer saveTimer: Timer {
        interval: 280
        repeat: false
        onTriggered: root.writeState()
    }

    property Process hyprProc: Process {
        command: []
        onExited: (exitCode, exitStatus) => {
            // a newer value arrived while hyprctl was busy
            if (root.ready) {
                // pushPointer() is only scheduled when an apply arrived while
                // running; harmless to leave idle otherwise
            }
        }
    }

    property Process saveProc: Process { command: [] }

    property Timer backlightTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: root.flushBacklight()
    }
    property Process backlightProc: Process {
        command: []
        onExited: (exitCode, exitStatus) => {
            if (root.pendingBacklight >= 0 && !backlightTimer.running) backlightTimer.start()
        }
    }

    property Timer kbdTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: root.flushKbd()
    }
    property Process kbdProc: Process {
        command: []
        onExited: (exitCode, exitStatus) => {
            if (root.pendingKbd >= 0 && !kbdTimer.running) kbdTimer.start()
        }
    }

    property Timer volumeTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: root.flushVolume()
    }
    property Process volumeProc: Process {
        command: []
        onExited: (exitCode, exitStatus) => {
            if (root.pendingVolume >= 0 && !volumeTimer.running) volumeTimer.start()
        }
    }

    property Process muteProc: Process { command: [] }

    property Timer micTimer: Timer {
        interval: 45
        repeat: false
        onTriggered: root.flushMic()
    }
    property Process micProc: Process {
        command: []
        onExited: (exitCode, exitStatus) => {
            if (root.pendingMic >= 0 && !micTimer.running) micTimer.start()
        }
    }

    property Process micMuteProc: Process { command: [] }

    Component.onCompleted: {
        root.loadProc.running = true
        root.devicesProc.running = true
    }

    // Hyprland auto-reloads hyprland.lua when the file changes, which resets
    // runtime-only settings such as input:sensitivity and touchpad
    // scroll_factor back to config defaults. Re-apply the persisted pointer
    // settings right after every reload (e.g. after editing cursor settings in
    // the Super+Shift+C panel).
    property Connections hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event && String(event.name) === "configreloaded" && root.ready)
                root.pushPointer()
        }
    }
}
