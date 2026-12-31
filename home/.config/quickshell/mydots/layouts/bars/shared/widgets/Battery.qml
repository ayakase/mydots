import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../../../../core"

Item {
    id: w

    readonly property var dev: UPower.displayDevice
    readonly property bool ready: dev && dev.ready
    readonly property real pct: ready
        ? (dev.percentage <= 1 ? dev.percentage * 100 : dev.percentage) : -1
    readonly property bool plugged: ready && (dev.state === UPowerDeviceState.Charging
        || dev.state === UPowerDeviceState.FullyCharged)
    readonly property var icons: ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: {
                if (!w.ready) return "󰂑"
                if (w.plugged) return "󰂄"
                const i = Math.max(0, Math.min(10, Math.round(w.pct / 10)))
                return w.icons[i]
            }
            color: w.pct >= 0 && w.pct <= 15 && !w.plugged ? Theme.red : Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.ready ? Math.round(w.pct) + "%" : "--"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
