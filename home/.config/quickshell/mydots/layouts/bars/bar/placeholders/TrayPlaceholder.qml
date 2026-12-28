import QtQuick
import "../../../../core"

Row {
    spacing: 6

    Repeater {
        model: [
            { glyph: "V", tint: Theme.red },
            { glyph: "W", tint: Theme.teal },
            { glyph: "B", tint: Theme.accent }
        ]

        Rectangle {
            required property var modelData
            width: 16
            height: 16
            radius: 4
            color: Theme.alpha(modelData.tint, 0.85)
            Text {
                anchors.centerIn: parent
                text: modelData.glyph
                color: Theme.bg
                font.family: Theme.font
                font.pixelSize: 8
                font.bold: true
            }
        }
    }
}
