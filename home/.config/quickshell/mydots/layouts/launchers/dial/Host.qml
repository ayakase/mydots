// Host.qml — wrapper so the launchers component can be loaded as a visual item.
import QtQuick
import "."

Item {
    property alias surface: surfaceRoot

    Launcher { id: surfaceRoot }
}
