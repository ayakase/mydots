// WallpaperPanel.qml — wallpaper picker panel.
//
// Owned by the top bar. Opens from the bottom edge, keeps the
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

    // wallpaper style id; styles are self-contained files under wallpaper/
    // following the contract in wallpaper/README.md. The shared singleton
    // also lets the Super+U shell menu pick the style.
    readonly property string styleId: WallpaperStyle.styleId
    readonly property var styleOptions: WallpaperStyle.styles
    readonly property string styleSource: {
        switch (panel.styleId) {
        case "slats": return "wallpaper/WallpaperSlats.qml"
        case "hanging": return "wallpaper/WallpaperHanging.qml"
        case "strip": return "wallpaper/WallpaperStrip.qml"
        default: return "wallpaper/WallpaperArc.qml"
        }
    }
    readonly property bool overlayStyle: panel.styleMetaFor(panel.styleId).overlay === true

    function styleMetaFor(id) {
        return WallpaperStyle.metaFor(id)
    }

    function normalizeStyle(id) {
        return WallpaperStyle.normalize(id)
    }

    property bool pickerOpen: false
    property string browseFolder: ""
    property string browseParent: ""
    property var browseDirs: []
    property bool browseOk: false

    property string pendingApplyPath: ""
    property string queuedApplyPath: ""
    property string lastTransitionType: ""
    property string lastTransitionFamily: ""

    readonly property string scriptPath: Qt.resolvedUrl("../../../scripts/wallpapers.py").toString().replace("file://", "")
    readonly property int sheetH: 320
    readonly property int bottomGap: 18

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
        saveProc.command = ["python3", panel.scriptPath, "save",
            folder || "", path || "", WallpaperStyle.styleId || "arc"]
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

    function transitionFamily(type) {
        if (type === "wipe") return "wipe"
        if (type === "wave") return "wave"
        if (type === "top" || type === "bottom") return "linear"
        return "circle"
    }

    function pickTransition() {
        const pool = [
            { type: "wipe", family: "wipe" },
            { type: "wave", family: "wave" },
            { type: "grow", family: "circle" },
            { type: "outer", family: "circle" },
            { type: "center", family: "circle" },
            { type: "any", family: "circle" },
            { type: "top", family: "linear" },
            { type: "bottom", family: "linear" }
        ]
        let choices = pool.filter(function(t) {
            return t.type !== panel.lastTransitionType
                && t.family !== panel.lastTransitionFamily
        })
        if (choices.length === 0) choices = pool
        const pick = choices[Math.floor(Math.random() * choices.length)]
        panel.lastTransitionType = pick.type
        panel.lastTransitionFamily = panel.transitionFamily(pick.type)

        const args = ["--transition-type", pick.type]
        if (pick.type === "wipe") {
            const angles = [25, 35, 45, 60, 120, 135, 150, 215, 225, 315]
            args.push("--transition-angle", String(angles[Math.floor(Math.random() * angles.length)]))
        } else if (pick.type === "wave") {
            const angles = [0, 30, 45, 60, 90, 120, 135, 180, 225, 270]
            const waves = ["10,10", "12,12", "14,14", "16,16", "20,10", "10,20"]
            args.push("--transition-angle", String(angles[Math.floor(Math.random() * angles.length)]))
            args.push("--transition-wave", waves[Math.floor(Math.random() * waves.length)])
        } else if (pick.type === "grow" || pick.type === "outer") {
            const positions = [
                "top-left", "top-right", "bottom-left", "bottom-right",
                "left", "right", "top", "bottom", "0.25,0.3", "0.75,0.7"
            ]
            args.push("--transition-pos", positions[Math.floor(Math.random() * positions.length)])
        }
        const durations = [1.15, 1.3, 1.45]
        args.push("--transition-duration", String(durations[Math.floor(Math.random() * durations.length)]))
        args.push("--transition-fps", "60")
        return args
    }

    function applyNow(path) {
        if (!path) return
        panel.saveState(panel.wallFolder, path)
        if (applyProc.running) {
            panel.queuedApplyPath = path
            return
        }
        applyProc.command = ["awww", "img", path, "--resize", "crop"]
            .concat(panel.pickTransition())
        applyProc.running = true
    }

    function onStylePicked(index) {
        if (index < 0 || index >= panel.files.length) return
        panel.selectedIndex = index
    }

    function resetStyle(index) {
        panel.selectedIndex = index
        if (styleLoader.item && styleLoader.item.reset)
            styleLoader.item.reset(index)
    }

    function step(delta) {
        if (panel.pickerOpen || panel.files.length === 0) return
        if (styleLoader.item && styleLoader.item.step)
            styleLoader.item.step(delta)
    }

    function setStyle(id) {
        if (panel.normalizeStyle(id) !== id) return
        if (id === panel.styleId) return
        panel.pickerOpen = false
        WallpaperStyle.setStyle(id)
    }

    function cycleStyle() {
        let idx = 0
        for (let i = 0; i < panel.styleOptions.length; ++i)
            if (panel.styleOptions[i].id === panel.styleId) idx = i
        panel.setStyle(panel.styleOptions[(idx + 1) % panel.styleOptions.length].id)
    }

    function applySelected() {
        if (panel.files.length === 0 || panel.pickerOpen) return
        if (panel.selectedIndex >= 0 && panel.selectedIndex < panel.files.length) {
            panel.requestApply(panel.files[panel.selectedIndex].path)
            panel.dismiss()
        }
    }

    SurfaceState {
        id: life
        openDuration: panel.overlayStyle ? Motion.spatial : Motion.slide
        closeDuration: panel.overlayStyle ? Motion.slide : Motion.normal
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
    Shortcut { sequence: "S"; onActivated: panel.cycleStyle() }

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
        anchors.fill: parent
        color: Theme.overlay
        opacity: OverlayPrefs.enabled ? life.progress : 0
    }

    Rectangle {
        id: sheet

        x: 0
        y: panel.overlayStyle ? 0
            : panel.height - (panel.sheetH + panel.bottomGap)
                * Math.min(1, Math.max(0, life.progress))
        width: panel.width
        height: panel.overlayStyle ? panel.height : panel.sheetH
        radius: 0
        color: panel.overlayStyle ? "transparent" : Theme.bg
        border.width: panel.overlayStyle ? 0 : 1
        border.color: Theme.line
        clip: true
        opacity: panel.overlayStyle ? 1 : Math.min(1, life.progress * 1.8)

        // swallow clicks/wheel on the sheet itself; the strip cards and
        // controls sit above this and handle their own events
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: if (panel.overlayStyle) panel.dismiss()
            onWheel: (wheel) => {
                wheel.accepted = true
                panel.step(wheel.angleDelta.y > 0 ? -1 : 1)
            }
        }

        // ── top-left title ─────────────────────────────────────────────
        Rectangle {
            id: titlePill

            x: 24
            y: panel.overlayStyle ? 54 : 19
            width: titleRow.implicitWidth + (panel.overlayStyle ? 22 : 0)
            height: panel.overlayStyle ? 30 : 22
            radius: panel.overlayStyle ? 9 : 0
            color: panel.overlayStyle ? Theme.alpha(Theme.bg, 0.88) : "transparent"
            border.width: panel.overlayStyle ? 1 : 0
            border.color: Theme.line
            opacity: panel.overlayStyle ? Math.min(1, life.progress * 2.2) : 1

            RowLayout {
                id: titleRow
                anchors.centerIn: parent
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
            }
        }

        // ── active wallpaper style (see wallpaper/README.md) ──────────
        Loader {
            id: styleLoader

            anchors.fill: parent
            source: panel.styleSource
            asynchronous: false

            onLoaded: {
                item.width = Qt.binding(function() { return styleLoader.width })
                item.height = Qt.binding(function() { return styleLoader.height })
                item.files = Qt.binding(function() { return panel.files })
                item.openProgress = Qt.binding(function() {
                    return Math.max(0, Math.min(1, panel.progress))
                })
                item.inputEnabled = Qt.binding(function() { return !panel.pickerOpen })
                item.picked.connect(panel.onStylePicked)
                item.reset(panel.selectedIndex)
            }
        }

        // ── style switcher, top-right next to the folder selector ─────
        Row {
            id: styleBar

            anchors.right: folderBtn.left
            anchors.rightMargin: 8
            anchors.top: folderBtn.top
            spacing: 4
            opacity: panel.overlayStyle ? Math.min(1, life.progress * 2.2) : 1

            Repeater {
                model: panel.styleOptions

                delegate: Rectangle {
                    id: styleBtn

                    required property var modelData
                    readonly property bool current: panel.styleId === styleBtn.modelData.id

                    width: styleLabel.implicitWidth + 20
                    height: 30
                    radius: 8
                    color: styleBtn.current
                        ? (panel.overlayStyle ? Theme.mix(Theme.bg, Theme.accent, 0.20) : Theme.alpha(Theme.accent, 0.18))
                        : (styleMouse.containsMouse
                            ? (panel.overlayStyle ? Theme.mix(Theme.bg, Theme.accent, 0.12) : Theme.alpha(Theme.accent, 0.10))
                            : (panel.overlayStyle ? Theme.alpha(Theme.bg, 0.88) : Theme.alpha(Theme.fg, 0.04)))
                    border.width: 1
                    border.color: styleBtn.current ? Theme.accent : Theme.line

                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                    Text {
                        id: styleLabel
                        anchors.centerIn: parent
                        text: styleBtn.modelData.label
                        color: styleBtn.current ? Theme.accent : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: styleBtn.current
                    }

                    MouseArea {
                        id: styleMouse
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.setStyle(styleBtn.modelData.id)
                        onWheel: (wheel) => wheel.accepted = true
                    }
                }
            }
        }

        // ── folder selector, top-right corner ───────────────────────────
        Rectangle {
            id: folderBtn

            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.top: parent.top
            anchors.topMargin: panel.overlayStyle ? 54 : 14
            width: Math.min(panel.width * 0.44, folderLabel.implicitWidth + 56)
            height: 30
            radius: 9
            color: folderMouse.containsMouse || panel.pickerOpen
                ? (panel.overlayStyle ? Theme.mix(Theme.bg, Theme.accent, 0.18) : Theme.alpha(Theme.accent, 0.14))
                : (panel.overlayStyle ? Theme.alpha(Theme.bg, 0.88) : Theme.alpha(Theme.fg, 0.04))
            border.width: 1
            border.color: panel.pickerOpen ? Theme.accent : Theme.line
            opacity: panel.overlayStyle ? Math.min(1, life.progress * 2.2) : 1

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

                    Item { Layout.fillWidth: true }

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
                        panel.resetStyle(Math.max(0, Math.min(panel.files.length - 1, idx)))
                    else
                        panel.resetStyle(-1)
                    panel.pendingSelectPath = ""
                    panel.ready = true
                } catch (e) {
                    panel.files = []
                    panel.resetStyle(-1)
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
