// shell.qml — entry point. Loads the active theme's visual tree from
// themes/<name>/shell.qml and keeps shared pieces (lock screen, notification
// daemon, theme IPC) alive across switches.
import QtQuick
import Quickshell
import Quickshell.Io
import "core"

ShellRoot {
    Loader {
        source: ActiveTheme.ready
            ? Qt.resolvedUrl("themes/" + ActiveTheme.name + "/shell.qml")
            : ""
    }

    LockScreen {}
    Notifications {}

    IpcHandler {
        target: "theme"
        function next() { ActiveTheme.next() }
        function prev() { ActiveTheme.prev() }
        function set(name: string) { ActiveTheme.set(name) }
        function current(): string { return ActiveTheme.name }
        function list(): string { return ActiveTheme.available.join(",") }
    }
}
