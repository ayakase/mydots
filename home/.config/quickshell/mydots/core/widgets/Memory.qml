import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: w

    property var stats: ({})

    readonly property int pct: w.stats.mem_pct !== undefined ? w.stats.mem_pct : 0

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: "󰘚"
            color: w.pct >= 90 ? "#ff7b72" : Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: (w.stats.mem_used !== undefined ? w.stats.mem_used.toFixed(1) : "--") + "G"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
