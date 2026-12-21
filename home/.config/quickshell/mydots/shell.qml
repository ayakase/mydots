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
    ThemeMenu { id: themeMenu }

    IpcHandler {
        target: "theme"
        function menu() { themeMenu.show() }
        function toggle() { themeMenu.toggle() }
        function dismiss() { themeMenu.dismiss() }
        function next() { ActiveTheme.next() }
        function prev() { ActiveTheme.prev() }
        function set(name: string) { ActiveTheme.set(name) }
        function current(): string { return ActiveTheme.name }
        function list(): string { return ActiveTheme.available.join(",") }
        function state(): string {
            return JSON.stringify({
                open: themeMenu.open,
                selected: themeMenu.selected,
                current: ActiveTheme.name
            })
        }
    }
}
