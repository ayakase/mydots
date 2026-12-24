import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property bool enabled: false
    property string label: "󰾪"

    function refresh() {
        if (!getProc.running) getProc.running = true
    }

    function toggle() {
        toggleProc.running = true
        refreshTimer.start()
    }

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    Process {
        id: getProc
        command: ["sh", "-c", "exec \"$HOME/.config/quickshell/mydots/scripts/caffeine.py\""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    w.label = data.text.trim()
                    w.enabled = data.class === "activated"
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: toggleProc
        command: ["sh", "-c", "exec \"$HOME/.config/quickshell/mydots/scripts/caffeine.py\" --toggle"]
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: w.refresh()
    }

    Timer {
        id: refreshTimer
        interval: 400
        onTriggered: w.refresh()
    }

    Text {
        id: icon
        anchors.centerIn: parent
        text: w.label
        color: w.enabled ? Theme.green : Theme.muted
        font.family: Theme.font
        font.pixelSize: 12
    }
}
