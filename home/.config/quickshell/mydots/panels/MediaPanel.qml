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
    property real cavaPeak: 0.2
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
        const raw = []
        let peak = 0
        for (let i = 0; i < text.length; i++) {
            const idx = root.scale.indexOf(text.charAt(i))
            const v = idx <= 0 ? 0 : Math.pow(idx / 15, 0.85)
            raw.push(v)
            if (v > peak) peak = v
        }
        // normalise to the loudest channel so quiet passages still move
        root.cavaPeak = Math.max(0.12, peak, root.cavaPeak * 0.88)
        root.levels = raw.map(v => Math.min(1, Math.pow(v / root.cavaPeak, 0.8)))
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
            icon: "󰝚"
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
            height: 204

            Canvas {
                id: ring
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const cx = width / 2
                    const cy = height / 2
                    const n = root.levels.length
                    if (n === 0) return

                    let avg = 0
                    for (let i = 0; i < n; i++) avg += root.levels[i] || 0
                    avg /= n

                    const inner = 54 + avg * 6
                    const teal = [139, 213, 202]
                    const accent = [198, 160, 246]

                    // soft glow behind the ring
                    const glow = ctx.createRadialGradient(cx, cy, 20, cx, cy, inner + 48)
                    glow.addColorStop(0, "rgba(198,160,246,0.18)")
                    glow.addColorStop(0.55, "rgba(139,213,202,0.07)")
                    glow.addColorStop(1, "rgba(0,0,0,0)")
                    ctx.fillStyle = glow
                    ctx.fillRect(0, 0, width, height)

                    // faint guide rings
                    ctx.strokeStyle = "rgba(255,255,255,0.06)"
                    ctx.lineWidth = 1
                    ctx.beginPath()
                    ctx.arc(cx, cy, inner - 10, 0, Math.PI * 2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(cx, cy, inner + 48, 0, Math.PI * 2)
                    ctx.stroke()

                    for (let i = 0; i < n; i++) {
                        const a = -Math.PI / 2 + i * 2 * Math.PI / n
                        const v = Math.max(0, Math.min(1, root.levels[i] || 0))
                        const len = 4 + v * 44
                        const cr = Math.round(teal[0] + (accent[0] - teal[0]) * v)
                        const cg = Math.round(teal[1] + (accent[1] - teal[1]) * v)
                        const cb = Math.round(teal[2] + (accent[2] - teal[2]) * v)

                        ctx.beginPath()
                        ctx.strokeStyle = `rgba(${cr},${cg},${cb},${0.5 + v * 0.5})`
                        ctx.lineWidth = 3
                        ctx.lineCap = "round"
                        ctx.moveTo(cx + Math.cos(a) * inner, cy + Math.sin(a) * inner)
                        ctx.lineTo(cx + Math.cos(a) * (inner + len), cy + Math.sin(a) * (inner + len))
                        ctx.stroke()

                        // mirrored stub inside the ring
                        if (v > 0.06) {
                            ctx.beginPath()
                            ctx.strokeStyle = `rgba(${cr},${cg},${cb},0.22)`
                            ctx.lineWidth = 2
                            ctx.moveTo(cx + Math.cos(a) * (inner - 6), cy + Math.sin(a) * (inner - 6))
                            ctx.lineTo(cx + Math.cos(a) * (inner - 6 - v * 10), cy + Math.sin(a) * (inner - 6 - v * 10))
                            ctx.stroke()
                        }
                    }
                }

                Connections {
                    target: root
                    function onLevelsChanged() { ring.requestPaint() }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 96
                height: 96
                radius: 48
                color: Qt.rgba(1, 1, 1, 0.05)

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        width: 18
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰒮"
                        color: root.player && root.player.canGoPrevious ? Theme.fg : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 16

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.previous()
                        }
                    }

                    Text {
                        width: 26
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.playing ? "󰏤" : "󰐊"
                        color: root.hasTrack ? Theme.accent : Theme.muted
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
                        width: 18
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰒭"
                        color: root.player && root.player.canGoNext ? Theme.fg : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 16

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.next()
                        }
                    }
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

    }
}
