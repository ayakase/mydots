// Host.qml — instantiates the bar on every screen.
import QtQuick
import Quickshell
import "."

Item {
    Variants {
        model: Quickshell.screens
        Bar {}
    }
}
