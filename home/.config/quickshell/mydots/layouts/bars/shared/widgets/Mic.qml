import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property real level: SystemStats.micLevel
    property bool muted: SystemStats.micMuted

    function openMixer() {
        mixerProc.running = true
    }
    function adjust(delta) {
        scrollProc.dir = delta > 0 ? "i" : "d"
        scrollProc.running = true
    }
    function toggleMute() {
        muteProc.running = true
    }

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    Process {
        id: mixerProc
        command: ["sh", "-c", "command -v pavucontrol-qt >/dev/null && exec pavucontrol-qt -t 4 || exec pavucontrol -t 4"]
    }

    Process {
        id: scrollProc
        property string dir: "i"
        command: ["sh", "-c", "wpctl set-volume @DEFAULT_AUDIO_SOURCE@ " + (dir === "i" ? "5%+" : "5%-")]
    }

    Process {
        id: muteProc
        command: ["sh", "-c", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"]
    }

    Text {
        id: icon
        anchors.centerIn: parent
        text: w.muted ? "󰍭" : "󰍬"
        color: w.muted ? Theme.muted : Theme.fg
        font.family: Theme.font
        font.pixelSize: 12

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.MiddleButton) w.toggleMute()
                else w.openMixer()
            }
            onWheel: (wheel) => w.adjust(wheel.angleDelta.y)
        }
    }
}
