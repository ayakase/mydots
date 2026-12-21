// themes/sakura/shell.qml — Sakura skin: hanging center notch with side pods,
// soft petal dropdown panels, vertical list launcher, list power menu.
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
