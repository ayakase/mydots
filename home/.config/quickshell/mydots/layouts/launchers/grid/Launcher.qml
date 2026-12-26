// layouts/launchers/grid/Launcher.qml — animated app grid launcher.
//
// A centered 4×4 grid of dark-glass app tiles over the wallpaper. Tiles fly in
// with a stagger on open, smoothly reflow when search changes, lift on hover
// and scale up when selected; a sliding accent focus plate tracks the selected
// tile. Arrows / wheel move selection, click launches, Tab switches apps/windows.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."
import "../../../core"

Scope {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../../../scripts/state.py")
        .toString().replace("file://", "")

    readonly property int panelW: 700
    readonly property int panelH: 700
    readonly property int maxVisible: 16
    readonly property int cols: 4
    readonly property int tileW: 116
    readonly property int tileH: 112
    readonly property int colStep: 132
    readonly property int rowStep: 126
    readonly property real gridX: (root.panelW - (root.cols * root.tileW
        + (root.cols - 1) * (root.colStep - root.tileW))) / 2
    readonly property real gridY: 96

    property string mode: "apps"      // apps | windows
    property bool hosted: true
    property int entranceTick: 0

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()
    property string query: ""
    property int selected: 0

    property var allEntries: []
    property var filtered: []
    property var usage: ({})

    readonly property int shownCount: Math.min(root.filtered.length, root.maxVisible)
    readonly property var cur: (root.selected >= 0 && root.selected < root.filtered.length)
        ? root.filtered[root.selected] : null

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function appClass(t) {
        if (!t) return ""
        return (t.lastIpcObject && t.lastIpcObject.class) || t.appId || ""
    }

    function iconFor(e) {
        if (!e) return ""
        const n = root.mode === "windows" ? root.appClass(e).toLowerCase() : (e.icon || "")
        return n !== "" ? Quickshell.iconPath(n) : ""
    }

    function scoreOf(e) {
        return root.usage[e.id || e.name] || 0
    }

    function matches(e, q) {
        if (!q) return true
        if (root.mode === "windows") {
            return (e.title + " " + root.appClass(e)).toLowerCase().includes(q)
        }
        return ((e.name || "") + " " + (e.genericName || "") + " " +
                (e.comment || "") + " " + (e.id || "")).toLowerCase().includes(q)
    }

    function rebuildAll(force) {
        let list
        if (root.mode === "windows") {
            list = Hyprland.toplevels.values.filter(t => t.title && t.title.length > 0)
            list = list.slice().sort((a, b) => {
                if (!!b.activated !== !!a.activated) return b.activated ? 1 : -1
                return (a.title || "").localeCompare(b.title || "")
            })
        } else {
            list = DesktopEntries.applications.values.filter(e => !e.noDisplay)
            list = list.slice().sort((a, b) => {
                const d = root.scoreOf(b) - root.scoreOf(a)
                return d !== 0 ? d : (a.name || "").localeCompare(b.name || "")
            })
        }
        const changed = force || list.length !== root.allEntries.length ||
            list.some((e, i) => e !== root.allEntries[i])
        if (changed) root.allEntries = list
        return changed
    }

    function applyFilter(keepSelection) {
        const prev = keepSelection && root.filtered.length > 0
            ? root.filtered[Math.min(root.selected, root.filtered.length - 1)] : null
        const q = root.query.trim().toLowerCase()
        const list = q ? root.allEntries.filter(e => root.matches(e, q)) : root.allEntries.slice()
        root.filtered = list
        if (prev) {
            const idx = list.indexOf(prev)
            root.selected = (idx >= 0 && idx < root.maxVisible) ? idx : 0
        } else {
            root.selected = 0
        }
    }

    function refresh(keepSelection, force) {
        root.rebuildAll(force === true)
        root.applyFilter(keepSelection === true)
    }

    function setMode(m) {
        if (root.mode === m) return
        root.mode = m
        root.query = ""
        input.text = ""
        root.allEntries = []
        root.filtered = []
        root.refresh(false, true)
    }

    function openWith(m) {
        root.mode = m
        root.query = ""
        input.text = ""
        root.refresh(false, true)
        root.entranceTick++
        life.show()
        input.forceActiveFocus()
        focusTimer.restart()
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        life.hide()
    }

    function moveSel(delta) {
        if (root.shownCount === 0) return
        root.selected = Math.max(0, Math.min(root.shownCount - 1, root.selected + delta))
    }

    function bumpUsage(id) {
        if (!id) return
        const next = Object.assign({}, root.usage)
        next[id] = (next[id] || 0) + 1
        root.usage = next
        usageSave.command = ["python3", root.scriptPath, "set", "launcher_usage",
            JSON.stringify(next)]
        usageSave.running = true
    }

    function activate(i) {
        const e = root.filtered[i]
        if (!e) return
        root.dismiss()
        if (root.mode === "windows") {
            Hyprland.dispatch("focuswindow address:" + e.address)
        } else {
            root.bumpUsage(e.id || e.name)
            e.execute()
        }
    }

    Process {
        id: usageLoad
        command: ["python3", root.scriptPath, "get", "launcher_usage"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text)
                    if (o && typeof o === "object") {
                        root.usage = o
                        if (root.mode === "apps") root.refresh(false, true)
                    }
                } catch (e) {}
            }
        }
    }

    Process { id: usageSave; command: [] }

    Component.onCompleted: {
        root.refresh(false, true)
        usageLoad.running = true
    }

    Timer {
        interval: 300
        repeat: true
        running: root.mode === "apps" && root.allEntries.length === 0
        onTriggered: root.refresh(false, false)
    }

    Timer {
        interval: 700
        repeat: true
        running: root.open && root.mode === "windows"
        onTriggered: {
            if (root.rebuildAll(false)) root.applyFilter(true)
        }
    }

    Timer {
        id: focusTimer
        interval: Motion.focusDelay
        onTriggered: {
            if (!life.open) return
            input.forceActiveFocus()
            Qt.inputMethod.reset()
        }
    }

    SurfaceState {
        id: life
        openDuration: Motion.card
        closeDuration: Motion.fast
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: root.surfaceClosed()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (life.shown) root.openWith(root.mode)
    }

    function surfaceClosed() {
        root.query = ""
        input.text = ""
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
        WlrLayershell.layer: life.closing ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Left"; onActivated: root.moveSel(-1) }
        Shortcut { sequence: "Right"; onActivated: root.moveSel(1) }
        Shortcut { sequence: "Up"; onActivated: root.moveSel(-root.cols) }
        Shortcut { sequence: "Down"; onActivated: root.moveSel(root.cols) }
        Shortcut { sequence: "PageUp"; onActivated: root.moveSel(-8) }
        Shortcut { sequence: "PageDown"; onActivated: root.moveSel(8) }
        Shortcut { sequence: "Escape"; onActivated: root.dismiss() }
        Shortcut { sequence: "Return"; onActivated: root.activate(root.selected) }
        Shortcut { sequence: "Enter"; onActivated: root.activate(root.selected) }
        Shortcut { sequence: "Tab"; onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps") }
        Shortcut { sequence: "Backtab"; onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps") }

        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        Item {
            id: panel

            width: root.panelW
            height: root.panelH
            x: Math.round((parent.width - root.panelW) / 2)
            y: Math.max(12, Math.round((parent.height - root.panelH) / 2) - 24)
            opacity: life.progress
            scale: 0.96 + 0.04 * life.progress

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (event) => {
                    if (root.shownCount === 0) return
                    const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
                    if (dy === 0) return
                    root.moveSel(dy < 0 ? root.cols : -root.cols)
                    event.accepted = true
                }
            }

            // sliding focus plate behind the selected tile
            Rectangle {
                id: focusPlate

                readonly property int rank: root.selected
                readonly property int col: focusPlate.rank % root.cols
                readonly property int row: Math.floor(focusPlate.rank / root.cols)

                visible: root.filtered.length > 0
                x: root.gridX + focusPlate.col * root.colStep - 6
                y: root.gridY + focusPlate.row * root.rowStep - 6
                width: root.tileW + 12
                height: root.tileH + 12
                radius: 28
                z: 1
                color: Theme.alpha(Theme.accent, 0.10)
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.48)

                Behavior on x {
                    NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter }
                }
                Behavior on y {
                    NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter }
                }

                SequentialAnimation on opacity {
                    running: !Motion.reduced && root.open
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.55; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.0; to: 0.55; duration: 1400; easing.type: Easing.InOutSine }
                }
            }

            Repeater {
                model: root.allEntries

                delegate: Item {
                    id: node

                    required property int index
                    required property var modelData

                    readonly property int rank: root.filtered.indexOf(node.modelData)
                    readonly property bool shown: node.rank >= 0 && node.rank < root.maxVisible
                    readonly property int col: node.shown ? node.rank % root.cols : 0
                    readonly property int row: node.shown ? Math.floor(node.rank / root.cols) : 0
                    readonly property bool sel: node.shown && node.rank === root.selected
                    readonly property bool hoveredNow: nodeHover.hovered && node.shown

                    property bool armed: false

                    width: root.tileW
                    height: root.tileH
                    z: node.sel ? 10 : (node.hoveredNow ? 8 : 5)
                    x: !node.armed || !node.shown
                        ? root.panelW / 2 - width / 2
                        : root.gridX + node.col * root.colStep
                    y: !node.armed || !node.shown
                        ? root.panelH / 2 - height / 2
                        : root.gridY + node.row * root.rowStep
                    visible: node.shown
                    opacity: node.armed && node.shown ? 1 : 0
                    scale: !node.armed ? 0.45
                        : (node.sel ? 1.06 : (node.hoveredNow ? 1.035 : 1.0))

                    Behavior on x {
                        NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter }
                    }
                    Behavior on y {
                        NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: Motion.dur(Motion.normal); easing.type: Motion.enter }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter }
                    }

                    Timer {
                        id: armTimer
                        interval: Motion.stagger + Math.min(node.rank < 0 ? 0 : node.rank, root.maxVisible - 1) * Motion.staggerStep
                        onTriggered: node.armed = true
                    }

                    Component.onCompleted: {
                        if (root.shown) {
                            node.armed = false
                            armTimer.restart()
                        }
                    }

                    Connections {
                        target: root
                        function onEntranceTickChanged() {
                            node.armed = false
                            armTimer.interval = Motion.stagger
                                + Math.min(node.rank < 0 ? 0 : node.rank, root.maxVisible - 1) * Motion.staggerStep
                            armTimer.restart()
                        }
                        function onShownChanged() {
                            if (root.shown && !node.armed) armTimer.restart()
                        }
                    }

                    HoverHandler {
                        id: nodeHover
                        enabled: node.shown
                    }

                    Rectangle {
                        id: tile

                        anchors.fill: parent
                        radius: 22
                        color: node.sel
                            ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.30), 0.90)
                            : (node.hoveredNow
                                ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.16), 0.84)
                                : Theme.alpha(Theme.bg, 0.78))
                        border.width: node.sel ? 1.5 : 1
                        border.color: node.sel
                            ? Theme.accent
                            : (node.hoveredNow
                                ? Theme.accentSoft
                                : Theme.alpha(Theme.fg, 0.16))

                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                        Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                        Image {
                            id: nodeIcon

                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 20
                            width: 46
                            height: 46
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            source: root.iconFor(node.modelData)
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: nodeIcon.status !== Image.Ready
                            text: root.mode === "windows" ? "󰖯" : "󰀻"
                            color: node.sel ? Theme.accent : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 24
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            width: parent.width - 14
                            horizontalAlignment: Text.AlignHCenter
                            text: !node.shown ? "" : (root.mode === "windows"
                                ? (node.modelData.title || "") : (node.modelData.name || ""))
                            color: node.sel ? Theme.accent : Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: node.sel
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: node.shown
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activate(node.rank)
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 300
                width: emptyText.implicitWidth + 30
                height: 40
                radius: 14
                visible: root.filtered.length === 0
                color: Theme.alpha(Theme.bg, 0.78)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.14)

                Text {
                    id: emptyText
                    anchors.centerIn: parent
                    text: root.query !== ""
                        ? "no matches"
                        : (root.mode === "windows" ? "no open windows" : "loading…")
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }

            // search bar
            Rectangle {
                id: searchBar

                x: 24
                y: root.panelH - 24 - 46
                width: root.panelW - 48
                height: 46
                radius: 15
                color: Theme.alpha(Theme.bg, 0.84)
                border.width: 1
                border.color: input.activeFocus
                    ? Theme.alpha(Theme.accent, 0.62)
                    : Theme.alpha(Theme.fg, 0.16)

                Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: root.mode === "windows" ? "󰖯" : "󰍉"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    TextInput {
                        id: input

                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 15
                        selectionColor: Theme.accentSoft
                        selectedTextColor: Theme.on
                        clip: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text.length === 0
                            text: root.mode === "windows" ? "windows…" : "apps…"
                            color: Theme.dim
                            font: input.font
                        }

                        onTextChanged: {
                            root.query = text
                            root.applyFilter(false)
                        }
                        onActiveFocusChanged: {
                            if (activeFocus) Qt.inputMethod.reset()
                        }
                        Keys.onPressed: (event) => {
                            if (event.key === Qt.Key_Left) {
                                root.moveSel(-1)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Right) {
                                root.moveSel(1)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Up) {
                                root.moveSel(-root.cols)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Down) {
                                root.moveSel(root.cols)
                                event.accepted = true
                            } else if (event.key === Qt.Key_PageUp) {
                                root.moveSel(-8)
                                event.accepted = true
                            } else if (event.key === Qt.Key_PageDown) {
                                root.moveSel(8)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Escape) {
                                root.dismiss()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.activate(root.selected)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                root.setMode(root.mode === "apps" ? "windows" : "apps")
                                event.accepted = true
                            }
                        }
                    }

                    Item {
                        Layout.preferredWidth: modeLabel.implicitWidth
                        Layout.preferredHeight: 24

                        Text {
                            id: modeLabel
                            anchors.centerIn: parent
                            text: root.mode === "windows" ? "WINDOWS" : "APPS"
                            color: modeHover.hovered ? Theme.fg : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.letterSpacing: 1.4
                        }
                        HoverHandler { id: modeHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setMode(root.mode === "apps" ? "windows" : "apps")
                        }
                    }
                }
            }
        }
    }
}
