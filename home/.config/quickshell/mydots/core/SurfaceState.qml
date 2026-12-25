// SurfaceState.qml — explicit lifecycle for one animated surface.
//
//     hidden → opening → open → closing → hidden
//
// `progress` (0 hidden … 1 shown) is the single animated value. Surfaces bind
// their visuals (opacity, scale, slide position, morph geometry) to it and
// react to the `opened()` / `closed()` signals — no parallel timer dance.
//
// Interruptions are naturally reversible: show() during closing restarts the
// same animation from the current progress toward 1, hide() during opening
// turns it around toward 0. Stale completions cannot fire because each new
// transition stops the running animation and completion is only accepted when
// the animation actually reached its requested target.
import QtQuick
import Quickshell

QtObject {
    id: root

    // desired state (true = wants to be open) and animated progress 0..1
    property bool open: false
    property real progress: 0

    // explicit lifecycle state: hidden | opening | open | closing
    property string state: "hidden"

    // motion configuration (defaults come from Motion tokens)
    property int openDuration: Motion.normal
    property int closeDuration: Motion.fast
    property int openEasing: Motion.enter
    property int closeEasing: Motion.exit
    property var openCurve: []
    property var closeCurve: []
    property real openOvershoot: 1.70158
    property real closeOvershoot: 1.70158

    readonly property bool shown: root.state !== "hidden"
    readonly property bool active: root.state === "open"
    readonly property bool opening: root.state === "opening"
    readonly property bool closing: root.state === "closing"

    // emitted when a transition completes naturally
    signal opened()
    signal closed()

    function show() {
        if (root.open) return
        root.open = true
        root.state = "opening"
        root._run(1)
    }

    function hide() {
        if (!root.open && root.state !== "opening" && root.state !== "open") return
        root.open = false
        root.state = "closing"
        root._run(0)
    }

    function toggle() {
        if (root.open) root.hide()
        else root.show()
    }

    // snap back to hidden without animating (surface teardown only)
    function reset() {
        root._anim.stop()
        root.open = false
        root.state = "hidden"
        root.progress = 0
    }

    // jump straight to open without animating; used when a blob is handed off
    // between panels (the incoming panel is already open while the blob morphs)
    function showNow() {
        root._anim.stop()
        root.open = true
        root.state = "open"
        root.progress = 1
    }

    function _run(target) {
        root._anim.stop()

        // already there? settle immediately (no empty animation to wait for)
        if (Math.abs(root.progress - target) < 0.0001
                || Motion.reduced
                || (target === 1 ? root.openDuration : root.closeDuration) <= 0) {
            root.progress = target
            // Settle on the next tick: callers (and owner loaders) can finish
            // their own property change before opened()/closed() fires.
            Qt.callLater(root._settle)
            return
        }

        const full = target === 1 ? root.openDuration : root.closeDuration
        const remaining = Math.min(1, Math.abs(target - root.progress))
        root._anim.duration = Math.max(1, Math.round(full * Math.max(0.2, remaining)))
        root._anim.easing.type = target === 1 ? root.openEasing : root.closeEasing
        root._anim.easing.overshoot = target === 1 ? root.openOvershoot : root.closeOvershoot
        const curve = target === 1 ? root.openCurve : root.closeCurve
        if (curve && curve.length >= 6)
            root._anim.easing.bezierCurve = curve
        root._anim.to = target
        root._anim.start()
    }

    function _settle() {
        // ignore a stop()/cancel (or stale animation) that reports finished
        // before the current transition actually reached its target
        if (root.open) {
            if (root.state !== "opening" || root.progress < 0.999) return
            root.progress = 1
            root.state = "open"
            root.opened()
        } else {
            if (root.state !== "closing" || root.progress > 0.001) return
            root.progress = 0
            root.state = "hidden"
            root.closed()
        }
    }

    property NumberAnimation _anim: NumberAnimation {
        target: root
        property: "progress"
        onFinished: root._settle()
    }
}
