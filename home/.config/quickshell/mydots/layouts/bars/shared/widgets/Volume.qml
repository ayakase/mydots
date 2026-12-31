import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    property real level: SystemStats.vol
    property bool muted: SystemStats.volMuted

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
    function openSelector() {
        selectorProc.running = true
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Process {
        id: mixerProc
        command: ["sh", "-c", "command -v pavucontrol-qt >/dev/null && exec pavucontrol-qt -t 3 || exec pavucontrol -t 3"]
    }

    Process {
        id: scrollProc
        property string dir: "i"
        command: ["sh", "-c", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (dir === "i" ? "5%+" : "5%-")]
    }

    Process {
        id: muteProc
        command: ["sh", "-c", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"]
    }

    Process {
        id: selectorProc
        command: ["pavucontrol", "--tab=3"]
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: w.muted ? "󰝟" : (w.level >= 0.5 ? "󰕾" : "󰖀")
            color: w.muted ? Theme.muted : Theme.accent
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            text: Math.round(w.level * 100) + "%"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 12
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) w.toggleMute()
            else if (mouse.button === Qt.RightButton) w.openSelector()
            else w.openMixer()
        }
        onWheel: (wheel) => w.adjust(wheel.angleDelta.y)
    }
}
