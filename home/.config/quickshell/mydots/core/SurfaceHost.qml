// SurfaceHost.qml — mounts the active variant for one surface family
// (launcher, power menu or clipboard/keybind sheet).
//
// A variant is never torn down while one of its surfaces is still on screen:
// when the layout changes, the outgoing variant is un-hosted (it closes with
// its normal exit transition) and the new variant is loaded only after the
// old surface reports it is hidden. If the target flips back before closing
// finishes the swap is cancelled and the still-mounted variant is re-hosted.
import QtQuick
import Quickshell
import "."

Item {
    id: root

    property string kind: ""      // launcher | power | menu
    property string folder: ""    // layouts sub-folder (launchers | power | menus)
    property string target: ""    // committed or previewed variant id
    property bool ready: false

    property string loadedId: ""
    property string pending: ""

    readonly property var surface: loader.item ? loader.item.surface : null
    readonly property bool busy: root.surface ? root.surface.shown : false

    function pathFor(id) {
        return Qt.resolvedUrl("../layouts/" + root.folder + "/" + id + "/Host.qml")
    }

    function request(id) {
        if (!root.ready || !id) return
        if (root.loadedId === "") {
            root.loadNow(id)
            return
        }
        if (id === root.loadedId) {
            // target came back before the swap: cancel it and re-host
            if (root.pending !== "") {
                root.pending = ""
                if (root.surface) root.surface.hosted = true
            }
            return
        }
        if (!root.busy) {
            // nothing visible to protect: swap straight away
            root.loadNow(id)
            return
        }
        // let the outgoing surface close with its own animation first
        root.pending = id
        if (root.surface && root.surface.hosted) root.surface.hosted = false
    }

    function loadNow(id) {
        root.pending = ""
        root.loadedId = id
        loader.setSource(root.pathFor(id))
    }

    function onSurfaceIdle() {
        const s = root.surface
        if (!s) return
        if (s.hosted) return              // re-hosted while it was closing
        if (root.pending !== "") {
            const next = root.pending
            root.pending = ""
            root.loadedId = next
            loader.setSource(root.pathFor(next))
        }
    }

    onTargetChanged: root.request(root.target)
    onReadyChanged: if (root.ready) root.request(root.target)
    Component.onCompleted: if (root.ready) root.request(root.target)

    Loader {
        id: loader
        asynchronous: false
    }

    Connections {
        target: root.surface
        ignoreUnknownSignals: true
        function onSurfaceIdle() { root.onSurfaceIdle() }
    }
}
