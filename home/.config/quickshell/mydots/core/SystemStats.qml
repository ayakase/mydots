// SystemStats.qml — shared polling for cpu/mem/temps/fan/backlight/network
// plus speaker and microphone volume, so every theme's bar reads one source.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property var stats: ({})
    readonly property int backlight: root.stats.backlight !== undefined
        && root.stats.backlight !== null ? root.stats.backlight : 0
    readonly property int kbdBacklight: root.stats.kbd_backlight !== undefined
        && root.stats.kbd_backlight !== null ? root.stats.kbd_backlight : -1
    readonly property int kbdBacklightMax: root.stats.kbd_backlight_max !== undefined
        && root.stats.kbd_backlight_max !== null ? root.stats.kbd_backlight_max : 0
    property real vol: 0
    property bool volMuted: false
    property real micLevel: 0
    property bool micMuted: false

    property Process statsProc: Process {
        command: ["sh", "-c", "exec python3 \"$HOME/.config/quickshell/mydots/scripts/qs-stats.py\""]
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    root.stats = JSON.parse(line)
                } catch (e) {
                }
            }
        }
    }

    property Process volProc: Process {
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/Volume:\s*([0-9.]+)(\s*\[MUTED\])?/)
                if (m) {
                    root.vol = parseFloat(m[1])
                    root.volMuted = !!m[2]
                }
            }
        }
    }

    property Process micProc: Process {
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/Volume:\s*([0-9.]+)(\s*\[MUTED\])?/)
                if (m) {
                    root.micLevel = parseFloat(m[1])
                    root.micMuted = !!m[2]
                }
            }
        }
    }

    property Timer statsTimer: Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.statsProc.running) root.statsProc.running = true
        }
    }

    property Timer volTimer: Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.volProc.running) root.volProc.running = true
            if (!root.micProc.running) root.micProc.running = true
        }
    }
}
