import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    spacing: 8

    RowLayout {
        spacing: 3
        Text { text: "󰃠"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "100%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    }
    RowLayout {
        spacing: 3
        Text { text: "󰝟"; color: Theme.muted; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "0%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    }
    Text { text: "󰍭"; color: Theme.muted; font.family: Theme.font; font.pixelSize: 12 }
}
