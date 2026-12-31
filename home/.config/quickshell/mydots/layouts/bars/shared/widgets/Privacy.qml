import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property bool audio: false
    property bool video: false

    readonly property bool active: audio || video

    visible: active
    implicitWidth: active ? row.implicitWidth : 0
    implicitHeight: row.implicitHeight

    Process {
        id: privacyProc
        command: ["python3", Qt.resolvedUrl("../../../../scripts/privacy.py").toString().replace("file://", "")]
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    const data = JSON.parse(line)
                    w.audio = !!data.audio
                    w.video = !!data.video
                } catch (e) {
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!privacyProc.running) privacyProc.running = true
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Text {
            visible: w.video
            text: "󰍹"
            color: Theme.yellow
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            visible: w.audio
            text: "󰍬"
            color: Theme.yellow
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
