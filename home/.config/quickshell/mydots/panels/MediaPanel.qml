import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import ".."
import "."

// MediaPanel.qml — circular cava visualizer plus track controls.
Item {
    id: root

    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property bool hasTrack: player !== null && !!player.trackTitle && player.trackTitle.length > 0
    readonly property bool playing: hasTrack && player.isPlaying

    property var levels: root.zeroLevels()
    property real lastCava: 0
    property real pos: 0
    property real len: 0

    readonly property string scale: "0123456789abcdef"

    function zeroLevels() {
        const out = []
        for (let i = 0; i < 48; i++) out.push(0)
        return out
    }

    function applyBars(text) {
        if (!text || text.length < 2) return
        const out = []
        for (let i = 0; i < text.length; i++) {
            const idx = root.scale.indexOf(text.charAt(i))
            out.push(idx <= 0 ? 0 : idx / 15)
        }
        root.levels = out
        root.lastCava = Date.now()
    }

    function toggle() {
        if (root.player && root.player.canTogglePlaying) root.player.togglePlaying()
    }
    function next() {
        if (root.player && root.player.canGoNext) root.player.next()
    }
    function previous() {
        if (root.player && root.player.canGoPrevious) root.player.previous()
    }
    function mmss(s) {
        if (!isFinite(s) || s <= 0) return "0:00"
        const m = Math.floor(s / 60)
        const r = Math.floor(s % 60)
        return m + ":" + (r < 10 ? "0" : "") + r
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Process {
        id: cavaProc
        command: ["sh", "-c",
            "exec \"$HOME/.config/quickshell/mydots/scripts/cava.py\" bar --width 48 --bar " + root.scale + " --stb 3 --json"]
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    const data = JSON.parse(line)
                    if (data.text) root.applyBars(data.text)
                } catch (e) {
                }
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!cavaProc.running) cavaProc.running = true
        }
    }

    // fades the ring out when cava stops sending data
    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            if (Date.now() - root.lastCava <= 1200) return
            root.levels = root.levels.map(v => v * 0.75)
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.player) return
            root.pos = root.player.position || 0
            root.len = root.player.length || 0
        }
    }

    Column {
        id: body
        width: parent.width
        spacing: 8

        PanelHeader {
            width: parent.width
            title: "Media"
            sub: root.hasTrack ? (root.player.trackArtist || "unknown artist") : "nothing playing"
            meta: root.playing ? "playing" : (root.hasTrack ? "paused" : "")
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Item {
            width: parent.width
            height: 186

            Canvas {
                id: ring
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const cx = width / 2
                    const cy = height / 2
                    const n = root.levels.length
                    const inner = 62

                    ctx.beginPath()
                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.06)
                    ctx.lineWidth = 1
                    ctx.arc(cx, cy, inner - 9, 0, Math.PI * 2)
                    ctx.stroke()

                    for (let i = 0; i < n; i++) {
                        const a = -Math.PI / 2 + i * 2 * Math.PI / n
                        const v = Math.max(0, Math.min(1, root.levels[i] || 0))
                        const len = 5 + v * 38
                        ctx.beginPath()
                        ctx.strokeStyle = v > 0.72 ? Theme.accent : Theme.teal
                        ctx.lineWidth = 3
                        ctx.lineCap = "round"
                        ctx.moveTo(cx + Math.cos(a) * inner, cy + Math.sin(a) * inner)
                        ctx.lineTo(cx + Math.cos(a) * (inner + len), cy + Math.sin(a) * (inner + len))
                        ctx.stroke()
                    }
                }

                Connections {
                    target: root
                    function onLevelsChanged() { ring.requestPaint() }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 76
                height: 76
                radius: 38
                color: Theme.chip

                Text {
                    anchors.centerIn: parent
                    text: root.playing ? "󰏤" : "󰐊"
                    color: root.hasTrack ? Theme.accent : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 26
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggle()
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.hasTrack ? root.player.trackTitle : "No media"
            color: root.hasTrack ? Theme.fg : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
            font.bold: root.hasTrack
            elide: Text.ElideRight
        }

        // progress -----------------------------------------------------
        Rectangle {
            width: parent.width
            height: 4
            radius: 2
            color: Theme.chip

            Rectangle {
                width: root.len > 0 ? parent.width * Math.max(0, Math.min(1, root.pos / root.len)) : 0
                height: parent.height
                radius: 2
                color: Theme.accent
            }
        }

        RowLayout {
            width: parent.width

            Text {
                text: root.mmss(root.pos)
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.mmss(root.len)
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
        }

        // controls -----------------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 24

            Item { Layout.fillWidth: true }

            Text {
                text: "󰒮"
                color: root.player && root.player.canGoPrevious ? Theme.fg : Theme.dim
                font.family: Theme.font
                font.pixelSize: 20

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.previous()
                }
            }

            Text {
                text: root.playing ? "󰏤" : "󰐊"
                color: root.hasTrack ? Theme.accent : Theme.dim
                font.family: Theme.font
                font.pixelSize: 24

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggle()
                }
            }

            Text {
                text: "󰒭"
                color: root.player && root.player.canGoNext ? Theme.fg : Theme.dim
                font.family: Theme.font
                font.pixelSize: 20

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.next()
                }
            }

            Item { Layout.fillWidth: true }
        }
    }
}
