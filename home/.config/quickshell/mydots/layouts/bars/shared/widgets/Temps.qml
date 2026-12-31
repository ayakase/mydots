import QtQuick
import QtQuick.Layouts
import "../../../../core"

Item {
    id: w

    property var stats: ({})

    readonly property var temps: w.stats.temps !== undefined ? w.stats.temps : [null, null, null]

    function colour(v) {
        if (v === null || v === undefined) return Theme.muted
        if (v >= 90) return Theme.red
        if (v >= 85) return Theme.red
        if (v >= 80) return Theme.yellow
        return Theme.fg
    }
    function label(v) {
        return (v === null || v === undefined) ? "--" : String(v)
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 2

        Text {
            text: "󰔏"
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.label(w.temps[0])
            color: w.colour(w.temps[0])
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: "/"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.label(w.temps[1])
            color: w.colour(w.temps[1])
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: "/"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.label(w.temps[2])
            color: w.colour(w.temps[2])
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: "°C"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
