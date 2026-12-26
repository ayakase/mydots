// Host.qml — wrapper so the menus component can be loaded as a visual item.
import QtQuick
import "."

Item {
    property alias surface: surfaceRoot

    Menu { id: surfaceRoot }
}
