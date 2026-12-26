// Host.qml — wrapper so the launcher component can be loaded as a visual item.
import QtQuick
import "."

Item {
    property alias surface: surfaceRoot

    Launcher { id: surfaceRoot }
}
