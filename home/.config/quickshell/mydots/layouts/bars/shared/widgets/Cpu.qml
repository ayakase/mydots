import QtQuick
import QtQuick.Layouts
import "../../../../core"

Item {
    id: w

    property var stats: ({})

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: "󰍛"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: (w.stats.cpu !== undefined ? w.stats.cpu : "--") + "%"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
