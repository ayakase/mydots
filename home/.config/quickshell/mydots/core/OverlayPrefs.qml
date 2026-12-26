// OverlayPrefs.qml — common full-screen dim-backdrop setting for shell panels.
// Stored as the `overlay` boolean in mydots.db. Bar dropdown panels are attached
// to the top bar and are not affected.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property bool enabled: true
    property bool ready: false

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/state.py")
        .toString().replace("file://", "")

    function setEnabled(value) {
        const next = !!value
        if (next === root.enabled) return
        root.enabled = next
        saveProc.command = ["python3", root.scriptPath, "set", "overlay",
            next ? "true" : "false"]
        saveProc.running = true
    }

    function toggle() { root.setEnabled(!root.enabled) }

    property Process loadProc: Process {
        command: ["python3", root.scriptPath, "get", "overlay"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(this.text.trim())
                    if (typeof v === "boolean") root.enabled = v
                } catch (e) {}
                root.ready = true
            }
        }
    }

    property Process saveProc: Process { command: [] }

    Component.onCompleted: root.loadProc.running = true
}
