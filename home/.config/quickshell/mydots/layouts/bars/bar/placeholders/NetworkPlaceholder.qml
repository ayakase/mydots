// NetworkPlaceholder.qml — fixed-width slots matching Network.qml.
import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    spacing: 5
    implicitWidth: 197

    Text {
        Layout.preferredWidth: 14
        text: "󰖩"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: 12
    }
    Text {
        Layout.preferredWidth: 60
        text: "Home Wi-Fi"
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 12
        elide: Text.ElideRight
    }
    Text {
        Layout.preferredWidth: 54
        horizontalAlignment: Text.AlignRight
        text: "󰇚 12k"
        color: Theme.teal
        font.family: Theme.font
        font.pixelSize: 12
    }
    Text {
        Layout.preferredWidth: 54
        horizontalAlignment: Text.AlignRight
        text: "󰕒 3.2k"
        color: Theme.yellow
        font.family: Theme.font
        font.pixelSize: 12
    }
}
