import QtQuick
import Quickshell.Io
import "../../../../core"

// OpenCode pill: today's spend + this month's spend, clicked to open the
// OpenCode usage/limits panel.
Text {
    id: w

    signal activated()

    property var data: ({})
    property string pillText: "󰘦 N/A"

    readonly property bool available: w.data.ok === true

    text: w.pillText
    color: w.available ? Theme.fg : Theme.muted
    font.family: Theme.font
    font.pixelSize: 12
    verticalAlignment: Text.AlignVCenter

    Process {
        id: ocProc
        command: ["python3", Qt.resolvedUrl("../../../../scripts/opencode-panel.py").toString().replace("file://", "")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text)
                    w.data = payload
                    w.pillText = payload.ok && payload.pill ? payload.pill : "󰘦 N/A"
                } catch (e) {
                    w.pillText = "󰘦 N/A"
                }
            }
        }
    }

    Timer {
        interval: 120000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!ocProc.running) ocProc.running = true
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: w.activated()
    }
}
