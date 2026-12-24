import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property string label: "󰂲"
    property string state: "disabled"

    function refresh() {
        if (!btProc.running) btProc.running = true
    }

    function openManager() {
        managerProc.running = true
    }

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    Process {
        id: btProc
        command: ["sh", "-c", "exec \"$HOME/.config/quickshell/mydots/scripts/bluetooth-battery.py\""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    w.label = data.text.trim()
                    w.state = data.class || ""
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: managerProc
        command: ["sh", "-c", "command -v blueman-manager >/dev/null && exec blueman-manager"]
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: w.refresh()
    }

    Text {
        id: icon
        anchors.centerIn: parent
        text: w.label
        color: w.state.startsWith("disabled") || w.state.startsWith("disconnected")
               ? Theme.muted : Theme.fg
        font.family: Theme.font
        font.pixelSize: 12
    }
}
