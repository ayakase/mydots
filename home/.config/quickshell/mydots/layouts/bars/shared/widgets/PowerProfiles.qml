import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"

Item {
    id: w

    readonly property var modes: [
        { key: "saver", profile: "power-saver", icon: "󰾅" },
        { key: "balanced", profile: "balanced", icon: "󰾆" },
        { key: "performance", profile: "performance", icon: "󰓅" }
    ]

    property string current: ""

    function setProfile(key) {
        setProc.mode = key
        setProc.running = true
        refresh.start()
    }

    function cycle() {
        if (w.modes.length === 0) return
        let idx = w.modes.findIndex(m => m.profile === w.current)
        if (idx < 0) idx = 0
        w.setProfile(w.modes[(idx + 1) % w.modes.length].key)
    }

    function refresh() {
        if (!getProc.running) getProc.running = true
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Process {
        id: getProc
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: w.current = this.text.trim()
        }
    }

    Process {
        id: setProc
        property string mode: "balanced"
        command: ["sh", "-c", "exec \"$HOME/.config/quickshell/mydots/scripts/powerprofile.py\" set " + mode]
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: w.refresh()
    }

    Timer {
        id: refresh
        interval: 600
        onTriggered: w.refresh()
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: w.modes

            Text {
                required property var modelData
                text: modelData.icon
                color: w.current === modelData.profile ? Theme.accent : Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
                opacity: w.current === modelData.profile ? 1 : 0.55

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: w.setProfile(modelData.key)
                }
            }
        }
    }
}
