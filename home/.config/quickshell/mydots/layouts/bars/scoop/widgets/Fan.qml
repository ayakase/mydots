import QtQuick
import QtQuick.Layouts
import "../../../../core"

Item {
    id: w

    property var stats: ({})

    readonly property var fans: w.stats.fans !== undefined ? w.stats.fans : [0, 0]
    readonly property bool idle: (w.fans[0] || 0) === 0 && (w.fans[1] || 0) === 0

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: "󰈐"
            color: w.idle ? Theme.muted : Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.idle ? "Off" : (w.fans[0] || 0) + "/" + (w.fans[1] || 0) + " RPM"
            color: w.idle ? Theme.muted : Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
