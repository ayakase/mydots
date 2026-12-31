import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property string bars: "▁▁▁▁▁▁"

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Process {
        id: cavaProc
        command: ["sh", "-c", "exec \"$HOME/.config/quickshell/mydots/scripts/cava.py\" bar --width 6 --stb 3 --json"]
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    const data = JSON.parse(line)
                    if (data.text) w.bars = data.text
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

    Text {
        id: label
        anchors.centerIn: parent
        text: w.bars
        color: Theme.accent
        opacity: 0.9
        font.family: Theme.font
        font.pixelSize: 12
    }
}
