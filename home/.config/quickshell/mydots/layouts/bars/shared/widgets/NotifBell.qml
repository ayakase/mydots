import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

// NotifBell — notification history pill. Shows the unseen count; hover/click
// opens the history panel.
Item {
    id: w

    property var items: []
    property int total: 0
    property int unread: 0
    property bool ready: false

    readonly property string script: Qt.resolvedUrl("../../../../scripts/notifications.py")
        .toString().replace("file://", "")

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function runAction(args) {
        if (actionProc.running) return
        actionProc.command = ["python3", w.script].concat(args)
        actionProc.running = true
    }

    function seen() {
        if (w.unread > 0) runAction(["seen"])
    }

    function remove(id) {
        runAction(["delete", String(id)])
    }

    function clear() {
        runAction(["clear"])
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: w.unread > 0 ? "󰂚" : "󰂜"
            color: w.unread > 0 ? Theme.yellow : (w.total > 0 ? Theme.muted : Theme.dim)
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            visible: w.unread > 0
            text: w.unread > 99 ? "99+" : String(w.unread)
            color: Theme.yellow
            font.family: Theme.font
            font.pixelSize: 11
            font.bold: true
        }
    }

    Process {
        id: listProc
        command: ["python3", w.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    if (data.ok) {
                        w.items = data.items || []
                        w.total = Number(data.total) || 0
                        w.unread = Number(data.unread) || 0
                        w.ready = true
                    }
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: actionProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: refreshSoon.restart()
        }
    }

    Timer {
        id: refreshSoon
        interval: 120
        onTriggered: w.refresh()
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: w.refresh()
    }
}
