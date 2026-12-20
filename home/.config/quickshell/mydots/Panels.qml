pragma Singleton
import QtQuick

// Panels.qml — one open panel at a time, no matter which pill started it.
QtObject {
    property string active: ""

    function toggle(id) {
        active = (active === id) ? "" : id
    }

    function close() {
        active = ""
    }
}
