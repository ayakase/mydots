// layouts/menus/dock/Menu.qml — clipboard + keybind drawer.
//
// Right-side glass drawer that
// slides in from the right edge with no dark backdrop. Clipboard mode shows
// the history on the left and a live preview on the right — decoded text for
// text clips, and the actual decoded image for image clips (png/jpeg/webp…),
// with dimensions + size. History is read from the shared SQLite state store
// (scripts/state.py clipboard list/get/copy) and copied back via wl-copy with
// the right MIME type. Deleted entries go to Trash (auto-purged after 30 days
// and manually emptyable); keybind mode fills the drawer with the searchable
// keybind sheet.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../core"

Scope {
    id: root

    readonly property int panelW: 820
    readonly property int edge: 16
    readonly property int listW: 322
    readonly property string stateScript: Qt.resolvedUrl("../../../scripts/state.py")
        .toString().replace("file://", "")

    property string mode: "clipboard"   // clipboard | keys
    property bool hosted: true

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()
    property string title: ""
    property string query: ""
    property int selected: 0
    property var all: []
    property var items: []
    property bool loading: false
    property bool trashView: false
    property int trashCount: 0
    property int activeCount: 0

    // preview state
    property string previewKind: "none"   // none | loading | image | text | error
    property string previewSource: ""
    property string previewText: ""
    property string previewError: ""

    // inline image thumbnails in the list (decoded lazily, one at a time)
    property var thumbCache: ({})       // cacheKey -> local png path
    property var thumbSeen: ({})        // cacheKey -> queued/done (prevents duplicate jobs)
    property var thumbQueue: []
    property bool thumbBusy: false
    property bool thumbIndexed: false

    readonly property bool isClipboard: root.mode === "clipboard"
    readonly property string previewDir: (Quickshell.env("XDG_CACHE_HOME")
        || ((Quickshell.env("HOME") || "") + "/.cache")) + "/mydots/clipboard"
    readonly property string thumbDir: root.previewDir + "/thumbs"

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function parseKeybinds(text) {
        const out = []
        for (const raw of text.split("\n")) {
            const line = raw.replace(/\s+$/, "")
            if (line.trim().length === 0) continue
            const m = line.match(/^(.+?)\s{2,}(.*)$/)
            if (m) out.push({ id: "", key: m[1].trim(), label: m[2].trim(), isImage: false })
            else out.push({ id: "", key: "", label: line.trim(), isImage: false })
        }
        return out
    }

    function parseClips(text) {
        let data = []
        try {
            data = JSON.parse(text || "[]")
        } catch (e) {
            return []
        }
        const entries = Array.isArray(data)
            ? data
            : (data && Array.isArray(data.entries) ? data.entries : [])
        const out = []
        for (const e of entries) {
            const isImage = e.kind === "image"
            const ext = String(e.ext || "").toLowerCase()
            const width = Number(e.width || 0)
            const height = Number(e.height || 0)
            const dims = width > 0 && height > 0 ? (width + "×" + height) : ""
            const size = String(e.bytes || "")
            let label = String(e.label || "")
            if (isImage) {
                const parts = []
                if (ext) parts.push(ext.toUpperCase())
                if (dims) parts.push(dims)
                if (size) parts.push(size)
                label = parts.join(" · ") || "Image"
            } else if (!label) {
                label = "(empty)"
            }
            out.push({
                id: String(e.id),
                key: String(e.search || e.preview || label),
                isImage: isImage,
                ext: ext,
                bytes: size,
                width: width > 0 ? String(width) : "",
                height: height > 0 ? String(height) : "",
                mime: String(e.mime || (isImage ? "application/octet-stream" : "text/plain")),
                label: label,
                meta: isImage ? label : "Text",
                trashed: e.trashed === true
            })
        }
        return out
    }

    function refresh(keepSelection) {
        const q = root.query.trim().toLowerCase()
        const prev = root.selected
        root.items = q
            ? root.all.filter(it => (it.label + " " + (it.key || "")).toLowerCase().includes(q))
            : root.all
        if (keepSelection && root.items.length > 0)
            root.selected = Math.min(Math.max(0, prev), root.items.length - 1)
        else
            root.selected = 0
        if (root.isClipboard && life.open) root.schedulePreview()
    }

    function resetClipView() {
        root.all = []
        root.items = []
        root.selected = 0
        root.loading = true
        root.clearPreview()
        root.resetThumbs()
    }

    function fetchClips(keepSelection) {
        reader.keepSelection = !!keepSelection
        reader.command = ["python3", root.stateScript, "clipboard", "list"]
        if (root.trashView) reader.command = reader.command.concat(["--trash"])
        reader.running = true
    }

    function indexThumbs(keepSelection) {
        thumbIndexProc.keepSelection = !!keepSelection
        thumbIndexProc.command = ["sh", "-c", "ls -1 \"$1\" 2>/dev/null || true",
            "sh", root.thumbDir]
        thumbIndexProc.running = true
    }

    function toggleTrash() {
        if (!root.isClipboard) return
        root.trashView = !root.trashView
        root.query = ""
        if (contentLoader.item) contentLoader.item.clearSearch()
        root.all = []
        root.items = []
        root.selected = 0
        root.loading = true
        root.clearPreview()
        root.fetchClips(false)
    }

    function runClipAction(args) {
        if (actionProc.running) return
        actionProc.command = ["python3", root.stateScript, "clipboard"].concat(args)
        actionProc.running = true
    }

    function trashEntry(i) {
        const it = root.items[i]
        if (!it || !it.id) return
        root.runClipAction(["delete", it.id])
    }

    function restoreEntry(i) {
        const it = root.items[i]
        if (!it || !it.id) return
        root.runClipAction(["restore", it.id])
    }

    function purgeEntry(i) {
        const it = root.items[i]
        if (!it || !it.id) return
        root.runClipAction(["purge", it.id])
    }

    function emptyTrash() {
        if (root.trashCount <= 0) return
        root.runClipAction(["empty-trash"])
    }

    function deleteSelected() {
        if (!root.isClipboard) return
        if (root.trashView) root.purgeEntry(root.selected)
        else root.trashEntry(root.selected)
    }

    function clearPreview() {
        root.previewKind = "none"
        root.previewSource = ""
        root.previewText = ""
        root.previewError = ""
    }

    function currentItem() {
        if (root.selected < 0 || root.selected >= root.items.length) return null
        return root.items[root.selected]
    }

    // ── inline image thumbnails ─────────────────────────────────────
    function labelHash(text) {
        let h = 0
        const s = String(text || "")
        for (let i = 0; i < s.length; ++i) h = ((h << 5) + h + s.charCodeAt(i)) | 0
        return (h >>> 0).toString(16)
    }

    function thumbKeyFor(it) {
        if (!it || !it.isImage) return ""
        return "v2-" + String(it.id) + "-" + root.labelHash(String(it.label || it.meta || ""))
    }

    function thumbFor(it) {
        if (!it || !it.isImage) return ""
        return root.thumbCache[root.thumbKeyFor(it)] || ""
    }

    function requestThumb(it, urgent) {
        if (!it || !it.isImage || !it.id) return
        const key = root.thumbKeyFor(it)
        if (!key || root.thumbCache[key]) return
        if (root.thumbSeen[key]) {
            if (urgent) {
                const q = root.thumbQueue.slice()
                const idx = q.findIndex(job => job.key === key)
                if (idx > 0) {
                    const job = q.splice(idx, 1)[0]
                    q.unshift(job)
                    root.thumbQueue = q
                    root.pumpThumbs()
                }
            }
            return
        }
        const seen = Object.assign({}, root.thumbSeen)
        seen[key] = true
        root.thumbSeen = seen
        const job = { key: key, id: it.id, ext: it.ext || "bin" }
        const q = root.thumbQueue.slice()
        if (urgent) q.unshift(job)
        else q.push(job)
        root.thumbQueue = q
        root.pumpThumbs()
    }

    function pumpThumbs() {
        if (root.thumbBusy || root.thumbQueue.length === 0) return
        const job = root.thumbQueue[0]
        root.thumbQueue = root.thumbQueue.slice(1)
        const file = root.thumbDir + "/" + job.key + ".png"
        thumbProc.targetKey = job.key
        thumbProc.targetPath = file
        thumbProc.command = ["sh", "-c",
            "mkdir -p \"$1\" && { [ -s \"$4\" ] || python3 \"$2\" clipboard get \"$3\" | magick - -thumbnail '480x320^' -gravity center -extent 480x320 -strip \"png:$4\"; }",
            "sh", root.thumbDir, root.stateScript, job.id, file]
        root.thumbBusy = true
        thumbProc.running = true
    }

    function finishThumb(ok) {
        root.thumbBusy = false
        const key = thumbProc.targetKey
        const cur = root.currentItem()
        const selectedKey = cur && cur.isImage ? root.thumbKeyFor(cur) : ""
        if (ok) {
            const next = Object.assign({}, root.thumbCache)
            next[key] = thumbProc.targetPath
            root.thumbCache = next
            if (life.open && selectedKey === key) {
                root.previewSource = "file://" + thumbProc.targetPath
                root.previewKind = "image"
            }
        } else {
            const seen = Object.assign({}, root.thumbSeen)
            delete seen[key]
            root.thumbSeen = seen
            if (life.open && selectedKey === key) {
                root.previewKind = "error"
                root.previewError = "Could not load image preview"
            }
        }
        root.pumpThumbs()
    }

    function resetThumbs() {
        root.thumbCache = ({})
        root.thumbSeen = ({})
        root.thumbQueue = []
        root.thumbIndexed = false
    }

    function currentClipId() {
        const it = root.currentItem()
        return it ? it.id : ""
    }

    function schedulePreview() {
        if (!root.isClipboard) return
        previewTimer.restart()
    }

    function loadPreview() {
        if (!root.isClipboard) {
            root.clearPreview()
            return
        }
        const it = root.currentItem()
        if (!it) {
            root.clearPreview()
            return
        }
        if (it.isImage) {
            root.previewText = ""
            root.previewError = ""
            if (!it.id) {
                root.previewKind = "error"
                root.previewError = "This clip has no history id"
                root.previewSource = ""
                return
            }
            root.requestThumb(it, true)
            const path = root.thumbFor(it)
            if (path) {
                root.previewSource = "file://" + path
                root.previewKind = "image"
            } else {
                root.previewSource = ""
                root.previewKind = "loading"
            }
            return
        }

        root.previewKind = "loading"
        root.previewSource = ""
        root.previewText = ""
        root.previewError = ""
        if (!it.id) {
            root.previewKind = "error"
            root.previewError = "This clip has no history id"
            return
        }
        if (textProc.running) {
            previewTimer.restart()
            return
        }
        textProc.targetId = it.id
        textProc.command = ["python3", root.stateScript, "clipboard", "get", it.id]
        textProc.running = true
    }

    function openWith(m, instant) {
        root.mode = m
        root.title = m === "keys" ? "Keybinds" : "Clipboard"
        root.query = ""
        root.trashView = false
        root.trashCount = 0
        root.activeCount = 0
        root.resetClipView()
        if (contentLoader.item) contentLoader.item.clearSearch()
        if (m === "keys") {
            reader.keepSelection = false
            reader.command = ["sh", "-c", "cat \"$HOME/.config/quickshell/mydots/data/keybinds.txt\""]
            reader.running = true
        } else {
            root.indexThumbs(false)
        }
        if (m === "clipboard" && !cleanupProc.running) cleanupProc.running = true
        if (instant === true) life.showNow()
        else life.show()
        if (contentLoader.item) contentLoader.item.focusSearch()
        Qt.inputMethod.reset()
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        life.hide()
    }

    function closeNow() {
        if (!life.open && !life.shown) return
        life.reset()
        if (typeof root.surfaceClosed === "function") root.surfaceClosed()
    }

    function activate(i) {
        if (!life.open) return
        const it = root.items[i]
        if (!it) {
            root.dismiss()
            return
        }
        if (root.isClipboard && root.trashView) {
            root.restoreEntry(i)
            return
        }
        if (root.mode === "clipboard" && it.id !== "") {
            copyProc.command = ["python3", root.stateScript, "clipboard", "copy", it.id]
            copyProc.running = true
        }
        root.dismiss()
    }

    onSelectedChanged: {
        if (life.open && root.isClipboard) root.schedulePreview()
    }

    Process {
        id: reader
        property bool keepSelection: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.mode === "keys") {
                    root.all = root.parseKeybinds(this.text)
                    root.loading = false
                    root.refresh(false)
                    return
                }
                let meta = null
                try {
                    meta = JSON.parse(this.text || "{}")
                } catch (e) {
                    meta = null
                }
                if (meta && typeof meta === "object") {
                    if (typeof meta.trash === "boolean") root.trashView = meta.trash
                    root.trashCount = Number(meta.trashCount || 0)
                    root.activeCount = Number(meta.activeCount || 0)
                }
                root.all = root.parseClips(this.text)
                root.loading = false
                root.refresh(reader.keepSelection)
            }
        }
    }

    Process { id: copyProc; command: [] }

    Process {
        id: actionProc
        command: []
        onExited: root.fetchClips(true)
    }

    Process {
        id: thumbIndexProc
        property bool keepSelection: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                const cache = {}
                const lines = this.text.split("\n")
                for (let i = 0; i < lines.length; ++i) {
                    const name = lines[i].trim()
                    if (!name || name.indexOf("v2-") !== 0 || !name.endsWith(".png"))
                        continue
                    cache[name.slice(0, -4)] = root.thumbDir + "/" + name
                }
                root.thumbCache = cache
                root.thumbIndexed = true
                if (root.isClipboard) root.fetchClips(thumbIndexProc.keepSelection)
            }
        }
    }

    Process {
        id: textProc
        property string targetId: ""
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.isClipboard || root.currentClipId() !== textProc.targetId) {
                    if (life.open) root.schedulePreview()
                    return
                }
                const t = this.text
                root.previewText = t.length > 40000 ? t.slice(0, 40000) + "\n…" : t
                root.previewKind = "text"
            }
        }
    }

    Process {
        id: thumbProc
        property string targetKey: ""
        property string targetPath: ""
        command: []
        onExited: (exitCode, exitStatus) => root.finishThumb(exitCode === 0)
    }

    Process {
        id: cleanupProc
        command: ["sh", "-c",
            "mkdir -p \"$1/thumbs\" && find \"$1\" -maxdepth 1 -type f -mmin +30 -delete 2>/dev/null; find \"$1/thumbs\" -type f -mmin +43200 -delete 2>/dev/null || true",
            "sh", root.previewDir]
    }

    Timer {
        id: previewTimer
        interval: 80
        onTriggered: root.loadPreview()
    }

    SurfaceState {
        id: life
        openDuration: Motion.spatial
        closeDuration: Motion.spatial
        openEasing: Motion.spatialSpline
        closeEasing: Motion.spatialSpline
        openCurve: Motion.spatialCurve
        closeCurve: Motion.spatialCurve
        onClosed: root.surfaceClosed()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (life.shown)
            root.openWith(root.mode)
    }

    function surfaceClosed() {
        root.query = ""
        if (contentLoader.item) contentLoader.item.clearSearch()
        root.selected = 0
        root.all = []
        root.items = []
        root.loading = false
        root.trashView = false
        root.trashCount = 0
        root.activeCount = 0
        root.clearPreview()
        root.resetThumbs()
        root.surfaceIdle()
    }

    PanelWindow {
        id: win

        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            x: ShellLayout.railContentX - 2
            y: 0
            width: life.shown ? win.width - x : 0
            height: life.shown ? win.height : 0
        }

        // dim backdrop (only the Super+A launchers dropped their dialog background)
        Rectangle {
            x: ShellLayout.railContentX
            y: 0
            width: parent.width - x
            height: parent.height
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        LeftPanelBackdrop {
            id: backdrop
            active: life.shown
            target: panel
        }

        Rectangle {
            id: panel

            width: ShellLayout.railPanelWidth


            height: Math.round((parent.height - ShellLayout.barInset - ShellLayout.railBorder) * 2 / 3)


            // Anchor the panel top beside the hovered rail icon (Caelestia
            // style currentCenter tracking), clamped to the screen.
            y: Math.max(ShellLayout.barInset,
                Math.min(parent.height - ShellLayout.railBorder - height,
                    ShellLayout.railAnchorY - 28))
            x: ShellLayout.railContentX - (width + 16) * (1 - life.progress)
            radius: ShellLayout.panelRadius
            clip: true
            color: "transparent"

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: life.shown
                asynchronous: false
                opacity: life.open ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.dur(Motion.normal)
                        easing.type: Motion.enter
                    }
                }
                sourceComponent: Component {
                    Item {
                        id: contentPivot
                        function clearSearch() { inp.text = "" }
                        function focusSearch() { inp.forceActiveFocus() }
                x: panel.width / 2
                y: panel.height / 2
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(
                        backdrop.physM00, backdrop.physM01, 0, 0,
                        backdrop.physM01, backdrop.physM11, 0, 0,
                        0, 0, 1, 0,
                        0, 0, 0, 1)
                }

                Item {
                    id: contentStage
                    x: -panel.width / 2
                    y: -panel.height / 2
                    width: panel.width
                    height: panel.height

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: body

                anchors.fill: parent
                anchors.margins: 20
                spacing: 10

                // ── header ─────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 9

                    Text {
                        text: root.mode === "keys" ? "󰌌" : "󰅇"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }
                    Text {
                        text: root.mode === "keys" ? "Keybinds" : "Clipboard"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: !root.loading
                        width: countLabel.implicitWidth + 14
                        height: 20
                        radius: 8
                        color: Theme.alpha(Theme.accent, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.30)

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: root.items.length + (root.mode === "keys" ? " binds" : (root.trashView ? " in trash" : " clips"))
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                    Rectangle {
                        visible: root.mode === "clipboard" && root.trashCount > 0 && !root.trashView
                        width: trashPill.implicitWidth + 14
                        height: 20
                        radius: 8
                        color: Theme.alpha(Theme.red, 0.10)
                        border.width: 1
                        border.color: Theme.alpha(Theme.red, 0.30)
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleTrash()
                        }
                        Text {
                            id: trashPill
                            anchors.centerIn: parent
                            text: "󰩹 " + root.trashCount
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                    Rectangle {
                        visible: root.mode === "clipboard"
                        width: controlPill.implicitWidth + 14
                        height: 20
                        radius: 8
                        color: root.trashView
                            ? Theme.alpha(Theme.accent, 0.20)
                            : Theme.alpha(Theme.fg, 0.05)
                        border.width: 1
                        border.color: root.trashView ? Theme.accent : Theme.alpha(Theme.fg, 0.18)
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleTrash()
                        }
                        Text {
                            id: controlPill
                            anchors.centerIn: parent
                            text: root.trashView ? "History" : "Trash"
                            color: root.trashView ? Theme.accent : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                    Rectangle {
                        visible: root.mode === "clipboard" && root.trashView && root.trashCount > 0
                        width: emptyLabel.implicitWidth + 14
                        height: 20
                        radius: 8
                        color: Theme.alpha(Theme.red, 0.12)
                        border.width: 1
                        border.color: Theme.alpha(Theme.red, 0.34)
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.emptyTrash()
                        }
                        Text {
                            id: emptyLabel
                            anchors.centerIn: parent
                            text: "Empty"
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                }

                // ── search ────────────────────────────────────────────
                Rectangle {
                    id: searchBox

                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: 12
                    color: Theme.alpha(Theme.bg, 0.74)
                    border.width: 1
                    border.color: inp.activeFocus ? Theme.accent : Theme.alpha(Theme.fg, 0.14)

                    Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 9

                        Text {
                            text: "󰍉"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 14
                        }

                        TextInput {
                            id: inp

                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 14
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.on
                            clip: true

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: inp.text.length === 0
                                text: "search…"
                                color: Theme.dim
                                font: inp.font
                            }

                            onTextChanged: {
                                root.query = text
                                root.refresh()
                            }

                            Keys.onPressed: (event) => {
                                if (event.key === Qt.Key_Escape) {
                                    root.dismiss()
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Down) {
                                    root.selected = Math.min(root.selected + 1, Math.max(0, root.items.length - 1))
                                    list.positionViewAtIndex(root.selected, ListView.Contain)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Up) {
                                    root.selected = Math.max(root.selected - 1, 0)
                                    list.positionViewAtIndex(root.selected, ListView.Contain)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_PageDown) {
                                    root.selected = Math.min(root.selected + 8, Math.max(0, root.items.length - 1))
                                    list.positionViewAtIndex(root.selected, ListView.Contain)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_PageUp) {
                                    root.selected = Math.max(root.selected - 8, 0)
                                    list.positionViewAtIndex(root.selected, ListView.Contain)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.activate(root.selected)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Delete) {
                                    root.deleteSelected()
                                    event.accepted = true
                                } else if (event.key === Qt.Key_T
                                        && (event.modifiers & Qt.ControlModifier)) {
                                    root.toggleTrash()
                                    event.accepted = true
                                }
                            }
                        }

                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.fg, 0.10)
                }

                // ── list + preview ────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    Rectangle {
                        id: listPane

                        Layout.preferredWidth: root.listW
                        Layout.fillWidth: root.mode === "keys"
                        Layout.fillHeight: true
                        radius: 16
                        color: Theme.alpha(Theme.bg, 0.56)
                        border.width: 1
                        border.color: Theme.alpha(Theme.fg, 0.08)
                        clip: true

                        ListView {
                            id: list

                            anchors.fill: parent
                            anchors.margins: 6
                            clip: true
                            spacing: root.mode === "keys" ? 3 : 4
                            model: root.items
                            currentIndex: root.selected
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Rectangle {
                                id: row

                                required property int index
                                required property var modelData

                                readonly property bool current: row.index === root.selected
                                readonly property string thumbPath: root.thumbFor(row.modelData)

                                readonly property bool clipImage: root.mode === "clipboard"
                                    && row.modelData && row.modelData.isImage === true

                                width: list.width
                                height: root.mode === "keys" ? 34
                                    : (row.clipImage ? 132 : 48)
                                radius: 11
                                clip: row.clipImage
                                color: row.clipImage
                                    ? Theme.alpha(Theme.bg, 0.45)
                                    : (row.current ? Theme.alpha(Theme.accent, 0.24) : "transparent")
                                border.width: row.current ? 1 : 0
                                border.color: Theme.alpha(Theme.accent, 0.50)

                                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                                Component.onCompleted: {
                                    if (root.mode === "clipboard" && row.modelData
                                            && row.modelData.isImage)
                                        root.requestThumb(row.modelData)
                                }
                                onModelDataChanged: {
                                    if (root.mode === "clipboard" && row.modelData
                                            && row.modelData.isImage)
                                        root.requestThumb(row.modelData)
                                }

                                // row background / launch target (buttons below
                                // are declared later so they sit on top)
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activate(row.index)
                                }

                                // keybind rows
                                RowLayout {
                                    visible: root.mode === "keys"
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 12

                                    Text {
                                        Layout.preferredWidth: 238
                                        text: row.modelData.key
                                        color: row.current ? Theme.accent : Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        font.bold: row.current
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: row.modelData.label
                                        color: row.current ? Theme.fg : Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                }

                                // clipboard text rows
                                RowLayout {
                                    visible: root.mode === "clipboard" && !row.clipImage
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 10
                                    spacing: 9

                                    Rectangle {
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 9
                                        color: Theme.alpha(Theme.fg, 0.06)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.fg, 0.10)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰅇"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 13
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: row.modelData.label
                                        color: row.current ? Theme.fg : Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        font.bold: row.current
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Rectangle {
                                        visible: !root.trashView
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 7
                                        color: delTextMouse.containsMouse
                                            ? Theme.alpha(Theme.red, 0.22)
                                            : Theme.alpha(Theme.fg, 0.05)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.red, 0.32)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰩹"
                                            color: Theme.red
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                        }
                                        MouseArea {
                                            id: delTextMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                root.trashEntry(row.index)
                                            }
                                        }
                                    }
                                    Rectangle {
                                        visible: root.trashView
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 7
                                        color: restoreTextMouse.containsMouse
                                            ? Theme.alpha(Theme.green, 0.20)
                                            : Theme.alpha(Theme.fg, 0.05)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.green, 0.34)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "↺"
                                            color: Theme.green
                                            font.family: Theme.font
                                            font.pixelSize: 13
                                        }
                                        MouseArea {
                                            id: restoreTextMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                root.restoreEntry(row.index)
                                            }
                                        }
                                    }
                                    Rectangle {
                                        visible: root.trashView
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 7
                                        color: purgeTextMouse.containsMouse
                                            ? Theme.alpha(Theme.red, 0.22)
                                            : Theme.alpha(Theme.fg, 0.05)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.red, 0.32)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰅖"
                                            color: Theme.red
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                        }
                                        MouseArea {
                                            id: purgeTextMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                root.purgeEntry(row.index)
                                            }
                                        }
                                    }
                                }

                                // clipboard image rows: full-width cropped preview
                                Item {
                                    visible: root.mode === "clipboard" && row.clipImage
                                    anchors.fill: parent

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 10
                                        color: Theme.alpha(Theme.bg, 0.50)
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            visible: row.thumbPath !== ""
                                            source: row.thumbPath !== "" ? "file://" + row.thumbPath : ""
                                            fillMode: Image.PreserveAspectCrop
                                            horizontalAlignment: Image.AlignHCenter
                                            verticalAlignment: Image.AlignVCenter
                                            asynchronous: true
                                            cache: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: row.thumbPath === ""
                                            text: "󰋩"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 24
                                        }
                                    }

                                    Row {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 8
                                        anchors.top: parent.top
                                        anchors.topMargin: 8
                                        spacing: 6

                                        Rectangle {
                                            visible: !root.trashView
                                            width: 26
                                            height: 26
                                            radius: 8
                                            color: delImgMouse.containsMouse
                                                ? Theme.alpha(Theme.red, 0.40)
                                                : Theme.alpha(Theme.bg, 0.78)
                                            border.width: 1
                                            border.color: Theme.alpha(Theme.red, 0.38)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰩹"
                                                color: Theme.red
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                            }
                                            MouseArea {
                                                id: delImgMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (mouse) => {
                                                    mouse.accepted = true
                                                    root.trashEntry(row.index)
                                                }
                                            }
                                        }
                                        Rectangle {
                                            visible: root.trashView
                                            width: 26
                                            height: 26
                                            radius: 8
                                            color: restoreImgMouse.containsMouse
                                                ? Theme.alpha(Theme.green, 0.36)
                                                : Theme.alpha(Theme.bg, 0.78)
                                            border.width: 1
                                            border.color: Theme.alpha(Theme.green, 0.38)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "↺"
                                                color: Theme.green
                                                font.family: Theme.font
                                                font.pixelSize: 13
                                            }
                                            MouseArea {
                                                id: restoreImgMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (mouse) => {
                                                    mouse.accepted = true
                                                    root.restoreEntry(row.index)
                                                }
                                            }
                                        }
                                        Rectangle {
                                            visible: root.trashView
                                            width: 26
                                            height: 26
                                            radius: 8
                                            color: purgeImgMouse.containsMouse
                                                ? Theme.alpha(Theme.red, 0.40)
                                                : Theme.alpha(Theme.bg, 0.78)
                                            border.width: 1
                                            border.color: Theme.alpha(Theme.red, 0.38)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰅖"
                                                color: Theme.red
                                                font.family: Theme.font
                                                font.pixelSize: 11
                                            }
                                            MouseArea {
                                                id: purgeImgMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (mouse) => {
                                                    mouse.accepted = true
                                                    root.purgeEntry(row.index)
                                                }
                                            }
                                        }
                                    }
                                }

                            }
                        }

                        // empty / loading state
                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            visible: root.items.length === 0

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.loading ? "󰇙" : (root.mode === "keys" ? "󰌌" : "󰅇")
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 28
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.loading
                                    ? "loading…"
                                    : (root.query !== ""
                                        ? "no matches"
                                        : (root.mode === "keys" ? "no keybinds"
                                            : (root.trashView ? "trash is empty" : "clipboard is empty")))
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                        }
                    }

                    // preview pane (clipboard only)
                    Rectangle {
                        id: previewPane

                        visible: root.mode === "clipboard"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 16
                        color: Theme.alpha(Theme.bg, 0.52)
                        border.width: 1
                        border.color: Theme.alpha(Theme.fg, 0.08)
                        clip: true

                        // image preview fills the whole pane, cropped
                        Rectangle {
                            anchors.fill: parent
                            visible: root.previewKind === "image"
                            radius: 16
                            color: Theme.alpha(Theme.bg, 0.50)
                            clip: true

                            Image {
                                id: previewImage

                                anchors.fill: parent
                                source: root.previewKind === "image" ? root.previewSource : ""
                                fillMode: Image.PreserveAspectCrop
                                horizontalAlignment: Image.AlignHCenter
                                verticalAlignment: Image.AlignVCenter
                                asynchronous: true
                                cache: true
                                smooth: true

                                onStatusChanged: {
                                    if (previewImage.status === Image.Error && root.previewKind === "image") {
                                        root.previewKind = "error"
                                        root.previewError = "Could not load image preview"
                                    }
                                }
                            }
                        }

                        Flickable {
                            id: textFlick

                            anchors.fill: parent
                            anchors.margins: 12
                            visible: root.previewKind === "text"
                            clip: true
                            contentWidth: width
                            contentHeight: previewTextItem.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds

                            Text {
                                id: previewTextItem

                                width: textFlick.width
                                text: root.previewText
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 12
                                lineHeight: 1.25
                                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                textFormat: Text.PlainText
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            visible: root.previewKind === "loading"
                                || root.previewKind === "error"
                                || root.previewKind === "none"

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.previewKind === "error"
                                    ? "󰀨"
                                    : (root.previewKind === "loading" ? "󰇙" : "󰋩")
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 28
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: root.previewKind === "loading" || root.previewKind === "error"
                                text: root.previewKind === "loading"
                                    ? "loading…"
                                    : root.previewError
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    height: 18
                    spacing: 12

                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.loading
                            ? ""
                            : (root.selected + 1) + " / " + root.items.length
                                + (root.all.length > root.items.length ? " · " + root.all.length + " total" : "")
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }
            }
                }
            }
                    }
                }
        }
    }

    Component.onCompleted: {
        if (!cleanupProc.running) cleanupProc.running = true
    }
}
