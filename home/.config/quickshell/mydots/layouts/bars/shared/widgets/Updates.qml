import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property string label: "󰮯"

    function check() {
        if (!checkProc.running) checkProc.running = true
    }
    function openUpdater() {
        updaterProc.running = true
    }

    implicitWidth: labelItem.implicitWidth
    implicitHeight: labelItem.implicitHeight

    Process {
        id: checkProc
        command: ["sh", "-c", "exec python3 \"$HOME/.config/quickshell/mydots/scripts/updates.py\""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    w.label = data.text.trim()
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: updaterProc
        command: ["kitty", "-e", "yay", "-Syu"]
    }

    Timer {
        interval: 86400000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: w.check()
    }

    Text {
        id: labelItem
        anchors.centerIn: parent
        text: w.label
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 12

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: w.openUpdater()
        }
    }
}
