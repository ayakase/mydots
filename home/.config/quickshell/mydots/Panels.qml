pragma Singleton
import QtQuick

// Panels.qml — one open panel at a time, no matter which pill started it.
QtObject {
    property string active: ""

    function open(id) {
        active = id
    }

    function toggle(id) {
        active = (active === id) ? "" : id
    }

    function close() {
        active = ""
    }
}
