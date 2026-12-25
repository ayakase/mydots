// WallpaperStyle.qml — owns the wallpaper picker style id and its metadata.
// Shared by the Super+U shell menu and the wallpaper picker panel so choosing
// a style in either place updates the other immediately. The choice lives in
// ~/.local/state/mydots/wallpaper.json (written by scripts/wallpapers.py).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    // `overlay: true` styles draw directly over the desktop; the others use
    // the bottom sheet. Keep ids in sync with STYLES in scripts/wallpapers.py.
    readonly property var styles: [
        { id: "fan", label: "Fan", desc: "hand-fan cloud", overlay: true },
        { id: "louver", label: "Louver", desc: "opening slats", overlay: true },
        { id: "mobile", label: "Mobile", desc: "hanging prints", overlay: true },
        { id: "carousel", label: "Strip", desc: "bottom film strip", overlay: false }
    ]

    property string styleId: "fan"
    property bool ready: false

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/wallpapers.py")
        .toString().replace("file://", "")

    function normalize(id) {
        for (let i = 0; i < root.styles.length; ++i)
            if (root.styles[i].id === id) return id
        return "fan"
    }

    function metaFor(id) {
        for (let i = 0; i < root.styles.length; ++i)
            if (root.styles[i].id === id) return root.styles[i]
        return root.styles[0]
    }

    function labelFor(id) { return root.metaFor(id).label }

    function overlayFor(id) { return root.metaFor(id).overlay === true }

    function setStyle(id) {
        if (root.normalize(id) !== id) return false
        if (id === root.styleId) return false
        root.styleId = id
        saveProc.command = ["python3", root.scriptPath, "style", id]
        saveProc.running = true
        return true
    }

    property Process loadProc: Process {
        command: ["python3", root.scriptPath, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text)
                    root.styleId = root.normalize(payload.style)
                } catch (e) {
                    root.styleId = "fan"
                }
                root.ready = true
            }
        }
    }

    property Process saveProc: Process { command: [] }

    Component.onCompleted: loadProc.running = true
}
