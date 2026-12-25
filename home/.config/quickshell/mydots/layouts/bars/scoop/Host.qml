// Host.qml — instantiates the scoop bar on every screen.
import QtQuick
import Quickshell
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
