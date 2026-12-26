// Host.qml — wrapper so the power component can be loaded as a visual item.
import QtQuick
import "."

Item {
    property alias surface: surfaceRoot

    PowerMenu { id: surfaceRoot }
}
