import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../../../core"

Item {
    id: w

    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property bool hasTrack: player !== null && !!player.trackTitle && player.trackTitle.length > 0
    readonly property bool playing: hasTrack && player.isPlaying
    readonly property string title: {
        if (!hasTrack) return "No media"
        const t = player.trackTitle
        return t.length > 12 ? t.substring(0, 11) + "…" : t
    }

    function toggle() {
        if (w.player && w.player.canTogglePlaying) w.player.togglePlaying()
    }
    function seek(delta) {
        if (!w.player) return
        seekProc.args = delta > 0 ? "1+" : "1-"
        seekProc.running = true
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Process {
        id: seekProc
        property string args: "1+"
        command: ["playerctl", "position", args]
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Text {
            // fixed slot: play and pause never shift the title
            Layout.preferredWidth: 12
            horizontalAlignment: Text.AlignHCenter
            text: w.hasTrack ? (w.playing ? "󰏤" : "󰐊") : "󰝛"
            color: w.hasTrack ? Theme.accent : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: w.title
            color: w.hasTrack ? Theme.fg : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
