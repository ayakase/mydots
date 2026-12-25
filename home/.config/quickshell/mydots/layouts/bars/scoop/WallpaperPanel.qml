// WallpaperPanel.qml — full-width bottom wallpaper carousel.
//
// Owned by the scoop bar family. Opens from the bottom edge, keeps the
// selected wallpaper scaled and centred, lays every wallpaper out as an
// adjacent slanted parallelogram, and remembers the chosen folder/file.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../core"

PanelWindow {
    id: panel

    required property ShellScreen targetScreen
    property string panelId: "wallpaper"

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias progress: life.progress

    property string homeDir: ""
    property string wallFolder: ""
    property string currentPath: ""
    property string pendingSelectPath: ""
    property var files: []
    property int selectedIndex: -1
    property bool stateLoaded: false
    property bool ready: false

    // endless carousel: slots are a fixed window around baseSelected, the
    // animated scrollPos moves them; on settle the base shifts by whole cards
    property int baseSelected: 0
    property int targetScroll: 0
    property real scrollPos: 0

    property bool pickerOpen: false
    property string browseFolder: ""
    property string browseParent: ""
    property var browseDirs: []
    property bool browseOk: false

    property string pendingApplyPath: ""
    property string queuedApplyPath: ""

    readonly property string scriptPath: Qt.resolvedUrl("../../../scripts/wallpapers.py").toString().replace("file://", "")
    readonly property int sheetH: 320
    readonly property int bottomGap: 18
    readonly property int cardW: 220
    readonly property int cardH: 140
    readonly property int slant: 36
    readonly property int slotRadius: 12
    readonly property var cardSlots: {
        const out = []
        for (let k = -panel.slotRadius; k <= panel.slotRadius; ++k)
            out.push({ offset: k })
        return out
    }

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function prettyPath(p) {
        if (!p) return "~/Documents/Wallpapers"
        let s = String(p)
        if (panel.homeDir && s === panel.homeDir) return "~"
        if (panel.homeDir && s.indexOf(panel.homeDir + "/") === 0)
            return "~" + s.slice(panel.homeDir.length)
        return s
    }

    function dismiss() {
        if (Panels.active === panel.panelId) Panels.close()
        else life.hide()
    }

    function loadState() {
        stateProc.running = true
    }

    function runList(folder) {
        if (!folder) return
        listProc.command = ["python3", panel.scriptPath, "list", folder]
        listProc.running = true
    }

    function loadFolder(folder) {
        panel.wallFolder = folder
        panel.runList(folder)
    }

    function saveState(folder, path) {
        saveProc.command = ["python3", panel.scriptPath, "save", folder || "", path || ""]
        saveProc.running = true
    }

    function loadDirs(folder) {
        if (!folder) return
        panel.browseFolder = folder
        dirsProc.command = ["python3", panel.scriptPath, "dirs", folder]
        dirsProc.running = true
    }

    function togglePicker() {
        if (panel.pickerOpen) {
            panel.pickerOpen = false
            return
        }
        panel.pickerOpen = true
        panel.loadDirs(panel.wallFolder || (panel.homeDir + "/Documents/Wallpapers"))
    }

    function browseTo(folder) {
        if (!folder || folder === panel.browseFolder) return
        panel.loadDirs(folder)
    }

    function useBrowseFolder() {
        if (!panel.browseOk || !panel.browseFolder) return
        const chosen = panel.browseFolder
        panel.pickerOpen = false
        if (chosen === panel.wallFolder) return
        panel.wallFolder = chosen
        panel.pendingSelectPath = panel.currentPath
        panel.saveState(chosen, panel.currentPath)
        panel.runList(chosen)
    }

    function requestApply(path) {
        if (!path) return
        panel.currentPath = path
        panel.pendingApplyPath = path
        applyTimer.restart()
    }

    function applyNow(path) {
        if (!path) return
        panel.saveState(panel.wallFolder, path)
        if (applyProc.running) {
            panel.queuedApplyPath = path
            return
        }
        applyProc.command = [
            "awww", "img", path,
            "--resize", "crop",
            "--transition-type", "grow",
            "--transition-duration", "0.8"
        ]
        applyProc.running = true
    }

    function resetCarousel(index) {
        scrollAnim.stop()
        panel.baseSelected = index
        panel.targetScroll = 0
        panel.scrollPos = 0
        panel.selectedIndex = index
    }

    function animateScroll(target) {
        panel.targetScroll = target
        scrollAnim.stop()
        if (Math.abs(panel.scrollPos - target) < 0.0005) {
            panel.scrollPos = target
            panel.settleScroll()
            return
        }
        scrollAnim.from = panel.scrollPos
        scrollAnim.to = target
        scrollAnim.start()
    }

    function settleScroll() {
        const n = panel.files.length
        if (n <= 0) {
            panel.targetScroll = 0
            panel.scrollPos = 0
            return
        }
        const shift = panel.targetScroll
        if (shift !== 0) {
            panel.baseSelected = panel.mod(panel.baseSelected + shift, n)
            panel.selectedIndex = panel.baseSelected
        }
        panel.scrollPos = 0
        panel.targetScroll = 0
    }

    // click a visible card: slide its slot (offset) into the centre
    function pickOffset(offset, apply) {
        const n = panel.files.length
        if (n <= 0) return
        const next = panel.mod(panel.baseSelected + offset, n)
        panel.selectedIndex = next
        if (apply) panel.requestApply(panel.files[next].path)
        panel.animateScroll(offset)
    }

    // keyboard / wheel: endless stepping (wraps modulo the file count)
    function step(delta) {
        if (panel.pickerOpen || panel.files.length === 0) return
        const nextTarget = panel.targetScroll + delta
        if (Math.abs(nextTarget) > panel.slotRadius - 1) return
        panel.selectedIndex = panel.mod(panel.baseSelected + nextTarget, panel.files.length)
        panel.requestApply(panel.files[panel.selectedIndex].path)
        panel.animateScroll(nextTarget)
    }

    function applySelected() {
        if (panel.files.length === 0) return
        if (panel.selectedIndex >= 0 && panel.selectedIndex < panel.files.length)
            panel.requestApply(panel.files[panel.selectedIndex].path)
    }

    SurfaceState {
        id: life
        openDuration: Motion.slide
        closeDuration: Motion.normal
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: Panels.endClose(panel.panelId)
    }

    screen: panel.targetScreen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: life.shown
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-morph"
    WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Shortcut { sequence: "Escape"; onActivated: panel.dismiss() }
    Shortcut { sequence: "Left"; onActivated: panel.step(-1) }
    Shortcut { sequence: "Right"; onActivated: panel.step(1) }
    Shortcut { sequence: "Return"; onActivated: panel.applySelected() }
    Shortcut { sequence: "Enter"; onActivated: panel.applySelected() }
    Shortcut { sequence: "F"; onActivated: panel.togglePicker() }

    Connections {
        target: Panels
        function onActiveChanged() {
            if (Panels.active === panel.panelId) {
                Panels.cancelClose(panel.panelId)
                panel.pickerOpen = false
                panel.pendingSelectPath = panel.currentPath
                if (panel.stateLoaded) panel.runList(panel.wallFolder)
                else panel.loadState()
                life.show()
            } else {
                panel.pickerOpen = false
                if (life.open || life.shown) Panels.beginClose(panel.panelId)
                life.hide()
            }
        }
    }

    Component.onCompleted: {
        panel.loadState()
        if (Panels.active === panel.panelId) life.show()
    }

    // Clicking above the sheet closes the picker; clicking the sheet is
    // consumed by the sheet MouseArea below.
    MouseArea {
        anchors.fill: parent
        enabled: life.open
        onClicked: panel.dismiss()
    }

    Rectangle {
        id: sheet

        x: 0
        y: panel.height - (panel.sheetH + panel.bottomGap)
            * Math.min(1, Math.max(0, life.progress))
        width: panel.width
        height: panel.sheetH
        radius: 0
        color: Theme.bg
        border.width: 1
        border.color: Theme.line
        clip: true
        opacity: Math.min(1, life.progress * 1.8)

        // swallow clicks/wheel on the sheet itself; the carousel cards and
        // controls sit above this and handle their own events
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onWheel: (wheel) => {
                wheel.accepted = true
                panel.step(wheel.angleDelta.y > 0 ? -1 : 1)
            }
        }

        // ── top-left title ─────────────────────────────────────────────
        RowLayout {
            x: 24
            y: 19
            height: 22
            spacing: 8

            Text {
                text: "󰸉"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: 14
            }
            Text {
                text: "Wallpaper"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 13
                font.bold: true
            }
            Text {
                text: "· " + panel.files.length + " in folder"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        // ── horizontal endless parallelogram carousel ──────────────────
        // Cards are vertically centred in the sheet: equal space above and
        // below (selected card included, since scale is around its centre).
        Item {
            id: carousel

            x: 0
            y: 0
            width: panel.width
            height: panel.sheetH

            Repeater {
                model: panel.cardSlots

                delegate: Item {
                    id: card

                    required property var modelData
                    readonly property int offset: card.modelData.offset
                    readonly property int realIndex: panel.files.length > 0
                        ? panel.mod(panel.baseSelected + card.offset, panel.files.length)
                        : -1
                    readonly property var item: card.realIndex >= 0
                        ? panel.files[card.realIndex] : null
                    readonly property bool selected: card.offset === panel.targetScroll
                    readonly property bool inRange: card.realIndex >= 0

                    visible: panel.files.length > 0
                    x: carousel.width / 2 - (panel.cardW + panel.slant) / 2
                        + (card.offset - panel.scrollPos) * panel.cardW
                    y: (carousel.height - panel.cardH) / 2
                    width: panel.cardW + panel.slant
                    height: panel.cardH
                    z: card.selected ? 3 : 1
                    scale: card.selected ? 1.13 : 1.0
                    opacity: card.selected ? 1.0 : 0.68
                    transformOrigin: Item.Center

                    Behavior on scale {
                        NumberAnimation {
                            duration: Motion.card
                            easing.type: Motion.enter
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: Motion.dur(Motion.fast) }
                    }

                    // placeholder / fallback fill
                    Shape {
                        anchors.fill: parent
                        antialiasing: true

                        ShapePath {
                            fillColor: Theme.surface
                            strokeWidth: 0

                            startX: panel.slant
                            startY: 0
                            PathLine { x: panel.cardW + panel.slant; y: 0 }
                            PathLine { x: panel.cardW; y: panel.cardH }
                            PathLine { x: 0; y: panel.cardH }
                            PathLine { x: panel.slant; y: 0 }
                        }
                    }

                    Image {
                        id: wallpaperImage

                        x: 0
                        y: 0
                        width: panel.cardW
                        height: panel.cardH
                        source: card.item ? card.item.url : ""
                        sourceSize.width: 440
                        sourceSize.height: 280
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        mipmap: true
                        visible: status === Image.Ready
                        // shear the image into the same parallelogram as the
                        // outline: top edge shifted right by `slant`
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(
                                1, -panel.slant / panel.cardH, 0, panel.slant,
                                0, 1, 0, 0,
                                0, 0, 1, 0,
                                0, 0, 0, 1)
                        }
                    }

                    // outline / selected accent stroke
                    Shape {
                        anchors.fill: parent
                        antialiasing: true

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: card.selected ? Theme.accent : Theme.alpha(Theme.line, 0.9)
                            strokeWidth: card.selected ? 2 : 1

                            startX: panel.slant
                            startY: 0
                            PathLine { x: panel.cardW + panel.slant; y: 0 }
                            PathLine { x: panel.cardW; y: panel.cardH }
                            PathLine { x: 0; y: panel.cardH }
                            PathLine { x: panel.slant; y: 0 }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: panel.pickOffset(card.offset, true)
                        onWheel: (wheel) => {
                            wheel.accepted = true
                            panel.step(wheel.angleDelta.y > 0 ? -1 : 1)
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: panel.files.length === 0
                width: parent.width - 80
                horizontalAlignment: Text.AlignHCenter
                text: panel.ready
                    ? "No wallpapers in " + panel.prettyPath(panel.wallFolder)
                    : "Loading wallpapers…"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
                elide: Text.ElideMiddle
            }
        }

        // ── folder selector, top-right corner ───────────────────────────
        Rectangle {
            id: folderBtn

            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.top: parent.top
            anchors.topMargin: 14
            width: Math.min(panel.width * 0.44, folderLabel.implicitWidth + 56)
            height: 30
            radius: 9
            color: folderMouse.containsMouse || panel.pickerOpen
                ? Theme.alpha(Theme.accent, 0.14)
                : Theme.alpha(Theme.fg, 0.04)
            border.width: 1
            border.color: panel.pickerOpen ? Theme.accent : Theme.line

            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 6

                Text {
                    text: "󰉋"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 12
                }
                Text {
                    id: folderLabel
                    Layout.fillWidth: true
                    text: panel.prettyPath(panel.wallFolder)
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 10
                    elide: Text.ElideMiddle
                }
                Text {
                    text: "▾"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                }
            }

            MouseArea {
                id: folderMouse

                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: panel.togglePicker()
                onWheel: (wheel) => {
                    wheel.accepted = true
                    panel.step(wheel.angleDelta.y > 0 ? -1 : 1)
                }
            }
        }

        // ── folder picker popup (below the top-right selector) ────────
        Rectangle {
            id: picker

            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.top: folderBtn.bottom
            anchors.topMargin: 8
            width: Math.min(parent.width - 48, 440)
            height: 240
            visible: panel.pickerOpen
            z: 30
            radius: 14
            color: Theme.surface
            border.width: 1
            border.color: Theme.line

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton

                onWheel: (wheel) => wheel.accepted = true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "󰉋"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                    Text {
                        Layout.fillWidth: true
                        text: panel.prettyPath(panel.browseFolder)
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                    }

                    Rectangle {
                        width: 46
                        height: 24
                        radius: 7
                        color: upMouse.containsMouse ? Theme.alpha(Theme.accent, 0.16) : Theme.alpha(Theme.fg, 0.05)
                        border.width: 1
                        border.color: Theme.line

                        Text {
                            anchors.centerIn: parent
                            text: "↑"
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                        MouseArea {
                            id: upMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.browseTo(panel.browseParent)
                        }
                    }

                    Rectangle {
                        width: 48
                        height: 24
                        radius: 7
                        color: homeMouse.containsMouse ? Theme.alpha(Theme.accent, 0.16) : Theme.alpha(Theme.fg, 0.05)
                        border.width: 1
                        border.color: Theme.line

                        Text {
                            anchors.centerIn: parent
                            text: "Home"
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                        MouseArea {
                            id: homeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.browseTo(panel.homeDir)
                        }
                    }

                    Rectangle {
                        width: 24
                        height: 24
                        radius: 7
                        color: closeMouse.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.pickerOpen = false
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.line
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: dirList

                        anchors.fill: parent
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: panel.browseDirs

                        delegate: Rectangle {
                            id: dirRow

                            required property var modelData

                            width: dirList.width
                            height: 28
                            radius: 6
                            color: dirMouse.containsMouse ? Theme.alpha(Theme.accent, 0.12) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6

                                Text {
                                    text: "󰉋"
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: dirRow.modelData.name
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: "›"
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: dirMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.browseTo(dirRow.modelData.path)
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: panel.browseDirs.length === 0
                        text: panel.browseOk ? "No subfolders" : "Folder not readable"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: panel.browseDirs.length + " folders"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                    }

                    Rectangle {
                        width: 120
                        height: 28
                        radius: 8
                        color: panel.browseOk
                            ? (useMouse.containsMouse ? Theme.accent : Theme.alpha(Theme.accent, 0.85))
                            : Theme.alpha(Theme.fg, 0.06)

                        Text {
                            anchors.centerIn: parent
                            text: "Use this folder"
                            color: panel.browseOk ? Theme.on : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                        }
                        MouseArea {
                            id: useMouse
                            anchors.fill: parent
                            enabled: panel.browseOk
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.useBrowseFolder()
                        }
                    }
                }
            }
        }
    }

    NumberAnimation {
        id: scrollAnim
        target: panel
        property: "scrollPos"
        duration: Motion.slide
        easing.type: Motion.enter
        onFinished: panel.settleScroll()
    }

    // ── background processes ────────────────────────────────────────────
    Process {
        id: stateProc
        command: ["python3", panel.scriptPath, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text)
                    panel.homeDir = payload.home || panel.homeDir
                    panel.wallFolder = payload.folder || (panel.homeDir + "/Documents/Wallpapers")
                    panel.currentPath = payload.path || ""
                    panel.pendingSelectPath = panel.currentPath
                    panel.stateLoaded = true
                    panel.runList(panel.wallFolder)
                } catch (e) {
                    panel.wallFolder = panel.homeDir + "/Documents/Wallpapers"
                    panel.stateLoaded = true
                    panel.runList(panel.wallFolder)
                }
            }
        }
    }

    Process {
        id: listProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text)
                    panel.homeDir = payload.home || panel.homeDir
                    panel.wallFolder = payload.folder || panel.wallFolder
                    panel.files = payload.files || []
                    const want = panel.pendingSelectPath || panel.currentPath
                    let idx = 0
                    if (want) {
                        const found = panel.files.findIndex(f => f.path === want)
                        if (found >= 0) idx = found
                    }
                    if (panel.files.length > 0)
                        panel.resetCarousel(Math.max(0, Math.min(panel.files.length - 1, idx)))
                    else
                        panel.resetCarousel(-1)
                    panel.pendingSelectPath = ""
                    panel.ready = true
                } catch (e) {
                    panel.files = []
                    panel.resetCarousel(-1)
                    panel.ready = true
                }
            }
        }
    }

    Process {
        id: dirsProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text)
                    panel.homeDir = payload.home || panel.homeDir
                    panel.browseOk = payload.ok === true
                    if (payload.folder) panel.browseFolder = payload.folder
                    panel.browseParent = payload.parent || payload.folder || panel.browseFolder
                    panel.browseDirs = payload.dirs || []
                } catch (e) {
                    panel.browseOk = false
                    panel.browseDirs = []
                }
            }
        }
    }

    Process {
        id: saveProc
        command: []
    }

    Process {
        id: applyProc
        command: []
        onExited: {
            if (panel.queuedApplyPath !== "") {
                const next = panel.queuedApplyPath
                panel.queuedApplyPath = ""
                panel.applyNow(next)
            }
        }
    }

    Timer {
        id: applyTimer
        interval: 120
        onTriggered: {
            if (panel.pendingApplyPath !== "") {
                const path = panel.pendingApplyPath
                panel.pendingApplyPath = ""
                panel.applyNow(path)
            }
        }
    }
}
