import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    Process {
        id: hintProc
        command: ["qs", "-c", "mydots", "ipc", "call", "keys", "open"]
    }

    Text {
        id: icon
        anchors.centerIn: parent
        text: "󰌌"
        color: Theme.muted
        font.family: Theme.font
        font.pixelSize: 12

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: hintProc.running = true
        }
    }
}
