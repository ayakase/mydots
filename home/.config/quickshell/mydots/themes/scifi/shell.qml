// themes/scifi/shell.qml — sci-fi skin: pill islands bar, morph panels,
// radial dial launcher.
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
