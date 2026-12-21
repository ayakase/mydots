// ActiveTheme.qml — owns which theme is active. Reads the saved choice from
// $XDG_STATE_HOME/mydots/theme, loads that theme's theme.json tokens into
// Theme, and lets the root shell swap the visual tree via a Loader.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property var available: ["scifi", "aero", "sakura"]
    property string name: "scifi"
    property bool ready: false
    property string pending: ""

    function normalize(n) {
        return root.available.indexOf(n) >= 0 ? n : "scifi"
    }

    function set(n) {
        const next = root.normalize(n)
        if (root.ready && next === root.name) return
        Panels.close()
        root.pending = next

        tokensProc.command = ["sh", "-c",
            "cat \"$HOME/.config/quickshell/mydots/themes/" + next + "/theme.json\""]
        tokensProc.running = true

        saveProc.command = ["sh", "-c",
            "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/mydots\"; mkdir -p \"$d\" && printf '%s' \"$1\" > \"$d/theme\"",
            "sh", next]
        saveProc.running = true
    }

    function next() {
        const i = (root.available.indexOf(root.name) + 1) % root.available.length
        root.set(root.available[i])
    }

    function prev() {
        const i = (root.available.indexOf(root.name) - 1 + root.available.length) % root.available.length
        root.set(root.available[i])
    }

    property Process stateProc: Process {
        command: ["sh", "-c",
            "cat \"${XDG_STATE_HOME:-$HOME/.local/state}/mydots/theme\" 2>/dev/null || echo scifi"]
        stdout: StdioCollector {
            onStreamFinished: root.set(this.text.trim() || "scifi")
        }
    }

    property Process tokensProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                let tokens = null
                try {
                    tokens = JSON.parse(this.text)
                } catch (e) {
                    tokens = null
                }
                Theme.apply(tokens)
                const chosen = root.normalize(root.pending || root.name)
                root.name = chosen
                root.ready = true
            }
        }
    }

    property Process saveProc: Process {
        command: []
    }

    Component.onCompleted: stateProc.running = true
}
