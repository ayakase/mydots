// layouts/menus/folio/Menu.qml — "Folio" clipboard + keybind drawer.
//
// One fixed design (no more solid/glass/petal variants): a glass folio that
// slides in from the right edge with no dark backdrop. Clipboard mode shows
// the history on the left and a live preview on the right — decoded text for
// text clips, and the actual decoded image for image clips (png/jpeg/webp…),
// with dimensions + size. Enter/click copies the selected clip back to
// wl-copy using the right MIME type; keybind mode fills the drawer with the
// searchable keybind sheet.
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

    property string mode: "clipboard"   // clipboard | keys
    property bool hosted: true
    property bool previewOn: false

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

    // preview state
    property string previewKind: "none"   // none | loading | image | text | error
    property string previewSource: ""
    property string previewText: ""
    property string previewInfo: ""
    property string previewError: ""

    // inline image thumbnails in the list (decoded lazily, one at a time)
    property var thumbCache: ({})       // cacheKey -> local png path
    property var thumbSeen: ({})        // cacheKey -> queued/done (prevents duplicate jobs)
    property var thumbQueue: []
    property bool thumbBusy: false

    readonly property bool isClipboard: root.mode === "clipboard"
    readonly property string previewDir: (Quickshell.env("XDG_CACHE_HOME")
        || ((Quickshell.env("HOME") || "") + "/.cache")) + "/mydots/clipboard"
    readonly property string thumbDir: root.previewDir + "/thumbs"

    readonly property var mimeTypes: ({
        "png": "image/png",
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "webp": "image/webp",
        "gif": "image/gif",
        "bmp": "image/bmp",
        "svg": "image/svg+xml"
    })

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
        const out = []
        for (const raw of text.split("\n")) {
            if (!raw) continue
            const tab = raw.indexOf("\t")
            const id = tab >= 0 ? raw.slice(0, tab) : ""
            const body = tab >= 0 ? raw.slice(tab + 1) : raw
            const img = body.match(/^\[\[\s*binary data\s+(.+?)\s+([A-Za-z0-9]+)\s+(\d+)x(\d+)\s*\]\]$/)
            if (img) {
                const ext = img[2].toLowerCase()
                out.push({
                    id: id, key: "", isImage: true, ext: ext,
                    bytes: img[1], width: img[3], height: img[4],
                    label: ext.toUpperCase() + " · " + img[3] + "×" + img[4] + " · " + img[1],
                    meta: ext.toUpperCase() + " · " + img[3] + " × " + img[4] + " · " + img[1]
                })
                continue
            }
            if (/^\[\[\s*binary data/.test(body)) {
                const b = body.match(/binary data\s+(.+?)\s*\]\]/)
                const size = b ? b[1] : "binary"
                out.push({
                    id: id, key: "", isImage: true, ext: "bin",
                    bytes: size, width: "", height: "",
                    label: "Binary · " + size,
                    meta: "Binary · " + size
                })
                continue
            }
            const clean = body.replace(/\s+/g, " ").trim()
            out.push({ id: id, key: "", isImage: false, ext: "", label: clean, meta: "", bytes: "", width: "", height: "" })
        }
        return out
    }

    function refresh() {
        const q = root.query.trim().toLowerCase()
        root.items = q
            ? root.all.filter(it => (it.label + " " + (it.key || "")).toLowerCase().includes(q))
            : root.all
        root.selected = 0
        if (root.isClipboard && life.open) root.schedulePreview()
    }

    function clearPreview() {
        root.previewKind = "none"
        root.previewSource = ""
        root.previewText = ""
        root.previewInfo = ""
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
        return String(it.id) + "-" + root.labelHash(String(it.label || it.meta || ""))
    }

    function thumbFor(it) {
        if (!it || !it.isImage) return ""
        return root.thumbCache[root.thumbKeyFor(it)] || ""
    }

    function requestThumb(it) {
        if (!it || !it.isImage || !it.id) return
        const key = root.thumbKeyFor(it)
        if (!key || root.thumbCache[key] || root.thumbSeen[key]) return
        const seen = Object.assign({}, root.thumbSeen)
        seen[key] = true
        root.thumbSeen = seen
        const q = root.thumbQueue.slice()
        q.push({ key: key, id: it.id, ext: it.ext || "bin" })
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
            "mkdir -p \"$1\" && cliphist decode \"$2\" | magick - -thumbnail '96x96>' -strip \"png:$3\"",
            "sh", root.thumbDir, job.id, file]
        root.thumbBusy = true
        thumbProc.running = true
    }

    function finishThumb(ok) {
        root.thumbBusy = false
        const key = thumbProc.targetKey
        if (ok) {
            const next = Object.assign({}, root.thumbCache)
            next[key] = thumbProc.targetPath
            root.thumbCache = next
        } else {
            const seen = Object.assign({}, root.thumbSeen)
            delete seen[key]
            root.thumbSeen = seen
        }
        root.pumpThumbs()
    }

    function resetThumbs() {
        root.thumbCache = ({})
        root.thumbSeen = ({})
        root.thumbQueue = []
    }

    function currentClipId() {
        const it = root.currentItem()
        return it ? it.id : ""
    }

    function mimeFor(it) {
        if (!it) return "text/plain"
        if (!it.isImage) return "text/plain"
        return root.mimeTypes[(it.ext || "").toLowerCase()] || "application/octet-stream"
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
            root.previewKind = "loading"
            root.previewSource = ""
            root.previewText = ""
            root.previewError = ""
            root.previewInfo = it.meta || "Image"
            if (!it.id) {
                root.previewKind = "error"
                root.previewError = "This clip has no history id"
                return
            }
            if (imageProc.running) {
                previewTimer.restart()
                return
            }
            const ext = /^[A-Za-z0-9]{2,5}$/.test(it.ext || "") ? it.ext.toLowerCase() : "bin"
            const path = root.previewDir + "/" + it.id + "-" + Date.now() + "." + ext
            imageProc.targetId = it.id
            imageProc.targetPath = path
            imageProc.command = ["sh", "-c",
                "mkdir -p \"$1\" && cliphist decode \"$2\" > \"$3\"",
                "sh", root.previewDir, it.id, path]
            imageProc.running = true
            return
        }

        root.previewKind = "loading"
        root.previewSource = ""
        root.previewText = ""
        root.previewError = ""
        root.previewInfo = "Text"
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
        textProc.command = ["cliphist", "decode", it.id]
        textProc.running = true
    }

    function openWith(m, preview) {
        root.previewOn = !!preview
        root.mode = m
        root.title = m === "keys" ? "Keybinds" : "Clipboard"
        root.query = ""
        root.selected = 0
        root.all = []
        root.items = []
        root.loading = true
        root.clearPreview()
        root.resetThumbs()
        inp.text = ""
        reader.command = m === "keys"
            ? ["sh", "-c", "cat \"$HOME/.config/quickshell/mydots/data/keybinds.txt\""]
            : ["cliphist", "list"]
        reader.running = true
        if (m === "clipboard" && !cleanupProc.running) cleanupProc.running = true
        life.show()
        if (!root.previewOn) {
            inp.forceActiveFocus()
            Qt.inputMethod.reset()
        }
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        root.previewOn = false
        life.hide()
    }

    function activate(i) {
        if (root.previewOn || !life.open) return
        const it = root.items[i]
        if (!it) {
            root.dismiss()
            return
        }
        if (root.mode === "clipboard" && it.id !== "") {
            if (it.isImage) {
                copyProc.command = ["sh", "-c",
                    "cliphist decode \"$1\" | wl-copy --type \"$2\"",
                    "sh", it.id, root.mimeFor(it)]
            } else {
                copyProc.command = ["sh", "-c",
                    "cliphist decode \"$1\" | wl-copy",
                    "sh", it.id]
            }
            copyProc.running = true
        }
        root.dismiss()
    }

    onSelectedChanged: {
        if (life.open && root.isClipboard) root.schedulePreview()
    }

    Process {
        id: reader
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                root.all = root.mode === "keys" ? root.parseKeybinds(this.text) : root.parseClips(this.text)
                root.loading = false
                root.refresh()
            }
        }
    }

    Process { id: copyProc; command: [] }

    Process {
        id: imageProc
        property string targetId: ""
        property string targetPath: ""
        command: []
        onExited: (exitCode, exitStatus) => {
            if (!root.isClipboard || root.currentClipId() !== imageProc.targetId) {
                if (life.open) root.schedulePreview()
                return
            }
            if (exitCode === 0) {
                root.previewSource = "file://" + imageProc.targetPath
                root.previewKind = "image"
            } else {
                root.previewKind = "error"
                root.previewError = "Could not decode image preview"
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
                root.previewInfo = "Text · " + t.length + " chars"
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
            "mkdir -p \"$1\" && find \"$1\" -type f -mmin +30 -delete 2>/dev/null || true",
            "sh", root.previewDir]
    }

    Timer {
        id: previewTimer
        interval: 80
        onTriggered: root.loadPreview()
    }

    SurfaceState {
        id: life
        openDuration: Motion.slide
        closeDuration: Motion.card
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: root.surfaceClosed()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (Preview.active && Preview.kind === "menu")
            root.openWith("clipboard", true)
        else if (life.shown)
            root.openWith(root.mode, false)
    }

    function surfaceClosed() {
        root.previewOn = false
        root.query = ""
        inp.text = ""
        root.selected = 0
        root.all = []
        root.items = []
        root.loading = false
        root.clearPreview()
        root.resetThumbs()
        root.surfaceIdle()
    }

    PanelWindow {
        id: win

        visible: life.shown
        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: (root.previewOn || life.closing) ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: life.open && !root.previewOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // dim backdrop (only the Super+A launchers dropped their dialog background)
        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: life.progress

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        // soft floating shadows (right-edge folio slides over the dimmed wallpaper)
        Rectangle {
            x: panel.x - 12
            y: panel.y + 10
            width: panel.width + 24
            height: panel.height + 20
            radius: panel.radius + 12
            color: "#22000000"
            opacity: Math.min(1, life.progress * 1.4)
        }
        Rectangle {
            x: panel.x - 4
            y: panel.y + 5
            width: panel.width + 8
            height: panel.height + 10
            radius: panel.radius + 5
            color: "#3a000000"
            opacity: Math.min(1, life.progress * 1.4)
        }

        Rectangle {
            id: panel

            width: root.panelW
            height: parent.height - ShellLayout.windowTop - root.edge
            y: ShellLayout.windowTop
            x: parent.width - root.panelW - root.edge + (root.panelW + root.edge + 8) * (1 - life.progress)
            radius: 26
            clip: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.95) }
                GradientStop { position: 0.55; color: Theme.alpha(Theme.bg, 0.92) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.bg, 0.90) }
            }
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.40)
            opacity: Math.min(1, life.progress * 1.6)

            MouseArea { anchors.fill: parent }

            // soft ambient glow in the lower-right of the folio
            Rectangle {
                x: parent.width - 300
                y: parent.height - 300
                width: 420
                height: 420
                radius: 210
                color: Theme.alpha(Theme.accent, 0.05)
            }
            Rectangle {
                x: 36
                y: 270
                width: 260
                height: 260
                radius: 130
                color: Theme.alpha(Theme.teal, 0.035)
            }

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
                    Text {
                        Layout.fillWidth: true
                        text: root.mode === "keys"
                            ? "Super + /  ·  searchable keybind sheet"
                            : "Super + V  ·  click copies · preview on the right"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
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
                            text: root.items.length + (root.mode === "keys" ? " binds" : " clips")
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                    Keycap { label: "esc" }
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
                                text: root.mode === "keys" ? "filter keybinds…" : "search clipboard…"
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
                                }
                            }
                        }

                        Text {
                            text: root.mode === "keys" ? "KEYS" : "CLIP"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.letterSpacing: 1.3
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

                                width: list.width
                                height: root.mode === "keys" ? 34
                                    : (row.modelData.isImage ? 60 : 48)
                                radius: 11
                                color: row.current
                                    ? Theme.alpha(Theme.accent, 0.24)
                                    : "transparent"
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

                                // clipboard rows
                                RowLayout {
                                    visible: root.mode === "clipboard"
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 10
                                    spacing: 9

                                    Rectangle {
                                        Layout.preferredWidth: row.modelData.isImage ? 44 : 30
                                        Layout.preferredHeight: row.modelData.isImage ? 44 : 30
                                        radius: row.modelData.isImage ? 10 : 9
                                        color: row.modelData.isImage
                                            ? Theme.alpha(Theme.bg, 0.55)
                                            : Theme.alpha(Theme.fg, 0.06)
                                        border.width: 1
                                        border.color: row.modelData.isImage
                                            ? Theme.alpha(Theme.teal, 0.38)
                                            : Theme.alpha(Theme.fg, 0.10)
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            visible: row.thumbPath !== ""
                                            source: row.thumbPath !== "" ? "file://" + row.thumbPath : ""
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            cache: false
                                            sourceSize.width: 96
                                            sourceSize.height: 96
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !row.modelData.isImage || row.thumbPath === ""
                                            text: row.modelData.isImage ? "󰋩" : "󰅇"
                                            color: row.modelData.isImage ? Theme.teal : Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: row.modelData.isImage ? 18 : 14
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

                                    Text {
                                        text: row.modelData.isImage ? "IMG" : "TXT"
                                        color: row.modelData.isImage
                                            ? Theme.alpha(Theme.teal, 0.85)
                                            : Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 8
                                        font.letterSpacing: 1.1
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activate(row.index)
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
                                        : (root.mode === "keys" ? "no keybinds" : "clipboard is empty"))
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

                        Item {
                            anchors.fill: parent
                            anchors.margins: 12

                            RowLayout {
                                id: previewHead

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 18
                                spacing: 8

                                Text {
                                    text: "PREVIEW"
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: root.previewInfo
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                id: previewBody

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: previewHead.bottom
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 10

                                // image preview plate
                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.previewKind === "image"
                                    radius: 12
                                    color: Theme.alpha(Theme.bg, 0.50)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.fg, 0.08)

                                    Image {
                                        id: previewImage

                                        anchors.fill: parent
                                        anchors.margins: 8
                                        source: root.previewKind === "image" ? root.previewSource : ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                        smooth: true

                                        onStatusChanged: {
                                            if (previewImage.status === Image.Error && root.previewKind === "image") {
                                                root.previewKind = "error"
                                                root.previewError = "Could not load image preview"
                                            }
                                        }
                                    }
                                }

                                // decoded text preview
                                Flickable {
                                    id: textFlick

                                    anchors.fill: parent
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

                                // loading / error / empty message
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
                                        text: root.previewKind === "loading"
                                            ? "decoding preview…"
                                            : (root.previewKind === "error"
                                                ? root.previewError
                                                : "select a clipboard entry")
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                    }
                }

                // ── footer ────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    height: 18
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: root.mode === "keys"
                            ? "↑↓ / PgUp PgDn select · esc close"
                            : "↑↓ / PgUp PgDn select · ↵ copy to clipboard · esc close"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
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

    Connections {
        target: Preview
        function onChanged() {
            if (!root.hosted) return
            if (Preview.active && Preview.kind === "menu")
                root.openWith("clipboard", true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

    Component.onCompleted: {
        if (root.hosted && Preview.active && Preview.kind === "menu")
            root.openWith("clipboard", true)
        if (!cleanupProc.running) cleanupProc.running = true
    }
}
