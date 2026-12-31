import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// QuickPanel.qml — system controls in the top-bar quick settings panel.
// Merges the former Super+U System tab: display/sound sliders and pointer
// settings.
Item {
    id: root

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰒓"
            title: "Quick settings"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        ShellSystemTab {
            id: systemTab
            width: parent.width
            active: false
        }
    }
}
