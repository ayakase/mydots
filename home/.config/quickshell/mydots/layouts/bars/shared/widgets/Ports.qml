import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

// Ports pill: số cổng đang lắng nghe (TCP + UDP), bấm/hover mở panel.
Item {
    id: w

    property var ports: []
    property int tcpCount: 0
    property int udpCount: 0
    property string updated: ""
    property bool ready: false
    property bool killing: false
    property string status: ""
    property bool statusError: false

    readonly property int total: tcpCount + udpCount
    readonly property string script: Qt.resolvedUrl("../../../../scripts/ports.py").toString().replace("file://", "")

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function kill(pids) {
        if (!pids || pids.length === 0 || killProc.running) return
        const cmd = ["python3", w.script, "kill"]
        for (let i = 0; i < pids.length; ++i) cmd.push(String(pids[i]))
        w.killing = true
        w.status = "stopping pid " + pids.join(", ") + "…"
        w.statusError = false
        killProc.command = cmd
        killProc.running = true
        statusTimer.restart()
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Text {
            text: "󰒍"
            color: w.total > 0 ? Theme.accent : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            Layout.preferredWidth: 24
            horizontalAlignment: Text.AlignRight
            text: w.ready ? String(w.total) : "--"
            color: w.total > 0 ? Theme.fg : Theme.muted
            font.family: Theme.font
            font.pixelSize: 12
        }
    }

    Process {
        id: listProc
        command: ["python3", w.script]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    w.ready = true
                    if (data.ok) {
                        w.ports = data.ports || []
                        w.tcpCount = Number(data.tcp) || 0
                        w.udpCount = Number(data.udp) || 0
                        w.updated = data.updated || ""
                    }
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: killProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    w.status = data.message || data.error || ""
                    w.statusError = data.ok !== true
                } catch (e) {
                    w.status = "kill failed"
                    w.statusError = true
                }
                w.killing = false
                statusTimer.restart()
                refreshSoon.restart()
            }
        }
    }

    Timer {
        id: refreshSoon
        interval: 250
        onTriggered: w.refresh()
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: w.refresh()
    }

    Timer {
        id: statusTimer
        interval: 6000
        onTriggered: {
            w.status = ""
            w.statusError = false
        }
    }
}
