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

    readonly property int closingCount: Object.keys(closing).length
    // true while any panel is open or still closing
    readonly property bool busy: active !== "" || closingCount > 0

    function open(id) {
        active = id
        hold = false
        cancelClose(id)
    }

    function toggle(id) {
        active = (active === id) ? "" : id
        hold = false
        cancelClose(id)
    }

    function close() {
        active = ""
        hold = false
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
