// layouts/menus/cursor/Host.qml — wrapper for the right-side cursor panel.
import QtQuick
import "."

Item {
    property alias surface: surfaceRoot

    Menu { id: surfaceRoot }
}
