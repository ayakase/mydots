import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property var stats: ({})

    readonly property int pct: w.stats.backlight !== undefined && w.stats.backlight !== null
        ? w.stats.backlight : 0
    readonly property var icons: ["󰃞", "󰃟", "󰃟", "󰃠", "󰃠", "󰃠", "󰃠", "󰃠", "󰃠"]

    function adjust(delta) {
        adjustProc.dir = delta > 0 ? "i" : "d"
        adjustProc.running = true
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Process {
        id: adjustProc
        property string dir: "i"
        command: ["sh", "-c", "brightnessctl set " + (dir === "i" ? "1%+" : "1%-")]
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: w.icons[Math.max(0, Math.min(8, Math.round(w.pct / 12.5)))]
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.pct + "%"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => w.adjust(wheel.angleDelta.y)
    }
}
