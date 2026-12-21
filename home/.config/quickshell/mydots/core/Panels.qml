pragma Singleton
import QtQuick

// Panels.qml — one open panel at a time, no matter which pill started it.
QtObject {
    property string active: ""
    // set by drop-down panels while the pointer is over the panel card, so a
    // bar-side hover-close timer does not close it while the cursor crosses
    // the gap from the pill to the card
    property bool hold: false

    function open(id) {
        active = id
        hold = false
    }

    function toggle(id) {
        active = (active === id) ? "" : id
        hold = false
    }

    function close() {
        active = ""
        hold = false
    }
}
