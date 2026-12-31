import QtQuick
import Quickshell.Hyprland
import "../../../../core"

// WorkspacePills.qml — the little workspace squares used by the bar and by
// the panel's tab, so both render exactly the same thing.
Row {
    id: row

    spacing: 4

    Repeater {
        model: Hyprland.workspaces

        Rectangle {
            required property var modelData

            width: 26
            height: 26
            radius: 8
            color: modelData.focused ? Theme.accent
                 : (modelData.active ? Theme.chip : "transparent")

            Text {
                anchors.centerIn: parent
                text: modelData.id
                color: modelData.focused ? Theme.on : Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                onClicked: modelData.activate()
            }
        }
    }
}
