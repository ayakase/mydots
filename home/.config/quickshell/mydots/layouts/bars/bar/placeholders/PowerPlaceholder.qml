import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    spacing: 6

    Text {
        text: "󰾅"
        color: Theme.muted
        opacity: 0.55
        font.family: Theme.font
        font.pixelSize: 12
    }
    Text {
        text: "󰾆"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: 12
    }
    Text {
        text: "󰓅"
        color: Theme.muted
        opacity: 0.55
        font.family: Theme.font
        font.pixelSize: 12
    }
}
