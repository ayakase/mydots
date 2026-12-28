import QtQuick
import "../../../../core"

Row {
    spacing: 4

    Repeater {
        model: [1, 2]

        Rectangle {
            required property var modelData
            width: 26
            height: 26
            radius: 8
            color: modelData === 1 ? Theme.accent : "transparent"
            Text {
                anchors.centerIn: parent
                text: modelData
                color: modelData === 1 ? Theme.on : Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }
        }
    }
}
