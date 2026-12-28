import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    spacing: 6

    RowLayout {
        spacing: 4
        Text {
            Layout.preferredWidth: 12
            horizontalAlignment: Text.AlignHCenter
            text: "󰝛"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: "No media"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
    Text {
        text: "▁▁▁▁▁▁"
        color: Theme.accent
        opacity: 0.9
        font.family: Theme.font
        font.pixelSize: 12
    }
}
