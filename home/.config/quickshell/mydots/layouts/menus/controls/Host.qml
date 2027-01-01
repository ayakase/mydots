// Host.qml — wrapper so the controls menu can be loaded as a visual item.
import QtQuick
import "."

Item {
    property alias surface: surfaceRoot

    Menu { id: surfaceRoot }
}
