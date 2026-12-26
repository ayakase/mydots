import QtQuick
import QtQuick.Layouts
import "../../../../core"

// Network: fixed slots so changing numbers never shift the bar.
Item {
    id: w

    property var stats: ({})

    readonly property var wifi: w.stats.wifi !== undefined ? w.stats.wifi : null

    // at most three digits plus a unit: 999B, 9.9k, 999k, 1.2M ...
    function rate(bytes) {
        if (bytes === undefined || bytes === null || isNaN(bytes)) return "--"
        const v = Number(bytes)
        if (v < 1000) return Math.round(v) + "B"
        if (v < 10000) return (v / 1000).toFixed(1) + "k"
        if (v < 1000000) return Math.round(v / 1000) + "k"
        if (v < 10000000) return (v / 1e6).toFixed(1) + "M"
        if (v < 1e9) return Math.round(v / 1e6) + "M"
        return (v / 1e9).toFixed(1) + "G"
    }

    // icon 14 + ssid 60 + down 54 + up 54 + 3 gaps of 5
    implicitWidth: 197
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Text {
            Layout.preferredWidth: 14
            text: w.wifi ? "󰖩" : "󰖪"
            color: w.wifi ? Theme.accent : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            Layout.preferredWidth: 60
            text: w.wifi ? w.wifi.ssid : (w.stats.iface || "offline")
            color: w.wifi ? Theme.fg : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        Text {
            Layout.preferredWidth: 54
            horizontalAlignment: Text.AlignRight
            text: "󰇚 " + w.rate(w.stats.rx)
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            Layout.preferredWidth: 54
            horizontalAlignment: Text.AlignRight
            text: "󰕒 " + w.rate(w.stats.tx)
            color: Theme.yellow
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
