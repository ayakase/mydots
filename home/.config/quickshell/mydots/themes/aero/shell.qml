// themes/aero/shell.qml — Frutiger Aero skin: one continuous glossy glass
// bar, dropdown glass panels, start-menu grid launcher, circular power menu.
import QtQuick
import Quickshell
import "."
import "../../core"

Item {
    Variants {
        model: Quickshell.screens
        Bar {}
    }

    Launcher {}
    PowerMenu {}
    Menu {}
}
