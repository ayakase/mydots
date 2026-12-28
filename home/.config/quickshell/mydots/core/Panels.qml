pragma Singleton
import QtQuick

// Panels.qml — one open panel at a time, no matter which pill started it.
// Visibility / mutual-exclusion coordinator only: it owns which panel is
// active, whether the pointer is holding a dropdown open, and which panels
// are still playing their close transition.
QtObject {
    property string active: ""
    // set by drop-down panels while the pointer is over the panel card, so a
    // bar-side hover-close timer does not close it while the cursor crosses
    // the gap from the pill to the card
    property bool hold: false

    // panel ids currently animating out (ref-counted per id)
    property var closing: ({})

    // Drop-down panels register themselves here so a direct switch from one
    // open panel to another can hand the blob over: the incoming panel starts
    // from the outgoing panel's current rect and morphs (move + resize) into
    // its own target geometry.
    property var drops: ({})

    readonly property int closingCount: Object.keys(closing).length
    // true while any panel is open or still closing
    readonly property bool busy: active !== "" || closingCount > 0

    function registerDrop(id, item) {
        if (!id || !item) return
        const d = Object.assign({}, drops)
        d[id] = item
        drops = d
    }

    function unregisterDrop(id, item) {
        if (!id || drops[id] !== item) return
        const d = Object.assign({}, drops)
        delete d[id]
        drops = d
    }

    function open(id) {
        const prev = active
        if (id && prev && prev !== id) {
            const from = drops[prev]
            const to = drops[id]
            if (from && to && from.blobVisible && to.beginHandoffFrom
                    && to.beginHandoffFrom(from.handoffRect()))
                from.beginHandoffOut()
        }
        active = id
        hold = false
        cancelClose(id)
    }

    function toggle(id) {
        if (active === id) close()
        else open(id)
    }

    function close() {
        active = ""
        hold = false
    }

    // Immediate teardown used when the bar layout itself is reloaded or a
    // variant changes: panel hosts are about to be destroyed, so no close
    // animation can run to unregister them.
    function reset() {
        active = ""
        hold = false
        closing = ({})
    }

    function beginClose(id) {
        if (!id) return
        const c = Object.assign({}, closing)
        c[id] = (c[id] || 0) + 1
        closing = c
    }

    function endClose(id) {
        if (!id || !closing[id]) return
        const c = Object.assign({}, closing)
        if (c[id] <= 1) delete c[id]
        else c[id] = c[id] - 1
        closing = c
    }

    function cancelClose(id) {
        if (!id || !closing[id]) return
        const c = Object.assign({}, closing)
        delete c[id]
        closing = c
    }
}
