import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    spacing: 4
    implicitWidth: 40

    Text {
        text: "󰒍"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: 12
    }
    Text {
        Layout.preferredWidth: 24
        horizontalAlignment: Text.AlignRight
        text: "32"
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 12
    }
}
