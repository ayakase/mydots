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

        RowLayout {
            width: parent.width
            height: 204
            spacing: 6

            Item {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter

                Text {
                    anchors.centerIn: parent
                    text: "󰒮"
                    color: root.player && root.player.canGoPrevious ? Theme.fg : Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 22

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.previous()
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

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
                        const teal = [Math.round(Theme.teal.r * 255), Math.round(Theme.teal.g * 255), Math.round(Theme.teal.b * 255)]
                        const accent = [Math.round(Theme.accent.r * 255), Math.round(Theme.accent.g * 255), Math.round(Theme.accent.b * 255)]
                        const fg = [Math.round(Theme.fg.r * 255), Math.round(Theme.fg.g * 255), Math.round(Theme.fg.b * 255)]

                        const glow = ctx.createRadialGradient(cx, cy, 20, cx, cy, inner + 48)
                        glow.addColorStop(0, `rgba(${accent[0]},${accent[1]},${accent[2]},0.20)`)
                        glow.addColorStop(0.55, `rgba(${teal[0]},${teal[1]},${teal[2]},0.09)`)
                        glow.addColorStop(1, "rgba(0,0,0,0)")
                        ctx.fillStyle = glow
                        ctx.fillRect(0, 0, width, height)

                        ctx.strokeStyle = `rgba(${fg[0]},${fg[1]},${fg[2]},0.12)`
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
                    width: 84
                    height: 84
                    radius: 42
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

            Item {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter

                Text {
                    anchors.centerIn: parent
                    text: "󰒭"
                    color: root.player && root.player.canGoNext ? Theme.fg : Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 22

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.next()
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
