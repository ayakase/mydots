// Preview.qml — temporary "show the real thing" request while the pointer
// rests on a layout option in ShellMenu. Launcher / power menu / clipboard
// cards watch this and open themselves non-interactively.
pragma Singleton
import QtQuick

QtObject {
    id: root

    property string kind: ""     // launcher | power | menu
    property string mode: ""     // launcher: apps | windows
    property bool active: false

    signal changed()

    function request(k, m) {
        root.kind = k
        root.mode = m || ""
        root.active = true
        root.changed()
    }

    function clear() {
        if (!root.active && root.kind === "") return
        root.active = false
        root.kind = ""
        root.mode = ""
        root.changed()
    }
}
