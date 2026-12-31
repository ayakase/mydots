// Host.qml — instantiates this code-defined bar on every screen.
import QtQuick
import Quickshell
import "../shared"
import "."

Item {
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    Variants {
        model: Quickshell.screens
        BarSpace {}
    }
}
