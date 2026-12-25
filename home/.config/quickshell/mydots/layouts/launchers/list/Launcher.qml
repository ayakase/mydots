// layouts/launchers/list/Launcher.qml — "Petal rolodex" vertical launcher.
//
// A vertical focus wheel floating directly over the wallpaper (no dialog card
// or scrim): the current selection sits in a full petal card at the centre,
// neighbours above/below shrink, fade and recede along an arc as dark-glass
// cards, and reaching either end wraps like a rolodex. Arrow keys / PgUp /
// PgDn or the mouse wheel turn the wheel; hovering a neighbour only highlights
// it, clicking launches that row directly.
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

    readonly property int panelW: 620
    readonly property int panelH: 700
    readonly property int maxVisible: 16

    readonly property real carouselX: 20
    readonly property real carouselY: 82
    readonly property real carouselW: root.panelW - 40
    readonly property real carouselH: root.panelH - root.carouselY - 48
    readonly property real rowH: 84
    readonly property real rowStep: 70
    readonly property real centerY: root.carouselH / 2

    property string mode: "apps"
    property bool hosted: true
    property bool previewOn: false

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

    function detailFor(e) {
        if (!e) return ""
        if (root.mode === "windows") return root.appClass(e) || "Window"
        return e.genericName || e.comment || e.id || "Application"
    }

    // signed circular distance from the current selection (rolodex wrap)
    function offsetFor(rank) {
        const n = root.shownCount
        if (rank < 0 || rank >= n) return 99
        if (n <= 1) return 0
        let d = (rank - root.selected) % n
        if (d > n / 2) d -= n
        if (d < -n / 2) d += n
        return d
    }

    function scaleFor(off) {
        const a = Math.abs(off)
        if (a === 0) return 1.0
        if (a === 1) return 0.88
        if (a === 2) return 0.78
        if (a === 3) return 0.70
        if (a === 4) return 0.63
        return 0.56
    }

    function opacityFor(off) {
        const a = Math.abs(off)
        if (a === 0) return 1.0
        if (a === 1) return 0.82
        if (a === 2) return 0.60
        if (a === 3) return 0.38
        if (a === 4) return 0.18
        return 0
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
        root.selected = 0
        root.refresh(false, true)
    }

    function openWith(m, preview) {
        root.previewOn = !!preview
        root.mode = m
        root.query = ""
        input.text = ""
        root.selected = 0
        root.refresh(false, true)
        life.show()
        if (!root.previewOn) {
            input.forceActiveFocus()
            focusTimer.restart()
        }
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        root.previewOn = false
        life.hide()
    }

    function moveSel(delta) {
        if (root.shownCount === 0) return
        root.selected = ((root.selected + delta) % root.shownCount + root.shownCount) % root.shownCount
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
        if (root.previewOn) return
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
        if (root.hosted && Preview.active && Preview.kind === "launcher")
            root.openWith(Preview.mode === "windows" ? "windows" : "apps", true)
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
            if (!life.open || root.previewOn) return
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
        else if (Preview.active && Preview.kind === "launcher")
            root.openWith(Preview.mode === "windows" ? "windows" : "apps", true)
        else if (life.shown)
            root.openWith(root.mode, false)
    }

    function surfaceClosed() {
        root.previewOn = false
        root.query = ""
        input.text = ""
        root.selected = 0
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
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: root.open && !root.previewOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Left"; onActivated: root.moveSel(-1) }
        Shortcut { sequence: "Right"; onActivated: root.moveSel(1) }
        Shortcut { sequence: "Up"; onActivated: root.moveSel(-1) }
        Shortcut { sequence: "Down"; onActivated: root.moveSel(1) }
        Shortcut { sequence: "PageUp"; onActivated: root.moveSel(-6) }
        Shortcut { sequence: "PageDown"; onActivated: root.moveSel(6) }
        Shortcut { sequence: "Escape"; onActivated: root.dismiss() }
        Shortcut { sequence: "Return"; onActivated: root.activate(root.selected) }
        Shortcut { sequence: "Enter"; onActivated: root.activate(root.selected) }
        Shortcut { sequence: "Tab"; onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps") }
        Shortcut { sequence: "Backtab"; onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps") }

        // Super+A floats directly over the wallpaper: no scrim, no dialog card
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        Item {
            id: panel

            width: root.panelW
            height: root.panelH
            x: Math.round((parent.width - root.panelW) / 2)
            opacity: life.progress
            scale: 0.94 + 0.06 * life.progress
            y: Math.max(12, Math.round((parent.height - root.panelH) / 2) - 24) + 12 * (1 - life.progress)

            // ── drifting petals ──────────────────────────────────────────
            Repeater {
                model: [
                    { px: 26, py: 156, r: 24, s: 9, c: 0, a: 0.30 },
                    { px: 552, py: 210, r: -32, s: 8, c: 1, a: 0.26 },
                    { px: 34, py: 404, r: 48, s: 8, c: 2, a: 0.24 },
                    { px: 560, py: 470, r: -18, s: 9, c: 0, a: 0.28 },
                    { px: 44, py: 596, r: 18, s: 8, c: 1, a: 0.25 },
                    { px: 548, py: 610, r: -40, s: 7, c: 2, a: 0.22 }
                ]
                delegate: Rectangle {
                    required property var modelData

                    width: modelData.s
                    height: modelData.s * 0.62
                    radius: height / 2
                    color: Theme.alpha([Theme.accent, Theme.teal, Theme.yellow][modelData.c], modelData.a)
                    x: modelData.px
                    rotation: modelData.r

                    SequentialAnimation on y {
                        running: !Motion.reduced
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: modelData.py
                            to: modelData.py + 26
                            duration: 2800 + modelData.px * 4
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            from: modelData.py + 26
                            to: modelData.py
                            duration: 2800 + modelData.px * 4
                            easing.type: Easing.InOutSine
                        }
                    }
                }
            }

            // soft bloom behind the focused row
            Rectangle {
                x: (panel.width - width) / 2
                y: root.carouselY + root.centerY - height / 2
                width: 420
                height: 420
                radius: 210
                color: Theme.alpha(Theme.accent, 0.055)

                SequentialAnimation on scale {
                    running: !Motion.reduced
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 1.06; duration: 3200; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.06; to: 1.0; duration: 3200; easing.type: Easing.InOutSine }
                }
            }
            Rectangle {
                x: (panel.width - width) / 2
                y: root.carouselY + root.centerY - height / 2
                width: 280
                height: 280
                radius: 140
                color: Theme.alpha(Theme.teal, 0.035)
            }

            // ── floating search pill ─────────────────────────────────────
            Rectangle {
                x: searchBar.x - 2
                y: searchBar.y + 4
                width: searchBar.width + 4
                height: searchBar.height + 8
                radius: searchBar.radius + 3
                color: "#33000000"
            }

            Rectangle {
                id: searchBar

                x: 24
                y: 20
                width: root.panelW - 48
                height: 46
                radius: 16
                color: Theme.alpha(Theme.bg, 0.82)
                border.width: 1
                border.color: input.activeFocus ? Theme.accent : Theme.alpha(Theme.fg, 0.18)

                Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: root.mode === "windows" ? "󰖯" : "❀"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    TextInput {
                        id: input

                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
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
                            text: root.mode === "windows" ? "filter windows…" : "search apps…"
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
                            if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                                root.moveSel(-1)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                                root.moveSel(1)
                                event.accepted = true
                            } else if (event.key === Qt.Key_PageUp) {
                                root.moveSel(-6)
                                event.accepted = true
                            } else if (event.key === Qt.Key_PageDown) {
                                root.moveSel(6)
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
                            color: modeHover.hovered ? Theme.accent : Theme.muted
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

                    Keycap { label: "esc" }
                }
            }

            // ── rolodex wheel ────────────────────────────────────────────
            Item {
                id: carousel

                x: root.carouselX
                y: root.carouselY
                width: root.carouselW
                height: root.carouselH
                clip: true

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        if (root.shownCount === 0) return
                        const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
                        if (dy === 0) return
                        root.moveSel(dy < 0 ? 1 : -1)
                        event.accepted = true
                    }
                }

                Repeater {
                    model: root.allEntries

                    delegate: Item {
                        id: row

                        required property int index
                        required property var modelData

                        readonly property int rank: root.filtered.indexOf(row.modelData)
                        readonly property bool listed: row.rank >= 0 && row.rank < root.maxVisible
                        readonly property int off: row.listed ? root.offsetFor(row.rank) : 99
                        readonly property bool near: row.listed && Math.abs(row.off) <= 4
                        readonly property bool sel: row.listed && row.off === 0

                        width: carousel.width
                        height: root.rowH
                        y: root.centerY - root.rowH / 2
                            + (row.listed ? row.off * root.rowStep : (root.rowH + 40))
                        z: 20 - Math.min(10, Math.abs(row.off))
                        opacity: row.near ? root.opacityFor(row.off) : 0
                        scale: row.near ? root.scaleFor(row.off) : 0.56
                        enabled: row.near

                        Behavior on y { NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter } }
                        Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                        Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }

                        HoverHandler {
                            id: rowHover
                            enabled: row.near
                        }

                        // shadow under each floating card
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: 5
                            width: card.width
                            height: card.height
                            radius: card.radius
                            color: "#3a000000"
                        }

                        Rectangle {
                            id: card

                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: row.sel ? 84 : 62
                            radius: row.sel ? 24 : 18
                            color: row.sel
                                ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.30), 0.88)
                                : (rowHover.hovered
                                    ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.14), 0.82)
                                    : Theme.alpha(Theme.bg, 0.70))
                            border.width: row.sel ? 1.5 : 1
                            border.color: row.sel
                                ? Theme.alpha(Theme.accent, 0.72)
                                : (rowHover.hovered ? Theme.accentSoft : Theme.alpha(Theme.fg, 0.14))

                            Behavior on height { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                            Behavior on radius { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                            Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                            // accent spine on the selected petal
                            Rectangle {
                                visible: row.sel
                                x: 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: 3
                                height: parent.height - 28
                                radius: 1.5
                                color: Theme.accent

                                Behavior on height { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                            }

                            Rectangle {
                                id: iconWrap

                                anchors.verticalCenter: parent.verticalCenter
                                x: row.sel ? 18 : 24
                                width: row.sel ? 62 : 40
                                height: width
                                radius: row.sel ? 19 : 12
                                color: row.sel
                                    ? Theme.alpha(Theme.accent, 0.26)
                                    : (rowHover.hovered
                                        ? Theme.alpha(Theme.accent, 0.18)
                                        : Theme.alpha(Theme.bg, 0.46))
                                border.width: 1
                                border.color: row.sel
                                    ? Theme.alpha(Theme.accent, 0.58)
                                    : Theme.alpha(Theme.fg, 0.15)

                                Behavior on width { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                                Behavior on height { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                                Behavior on radius { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                                Behavior on x { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                                Image {
                                    id: rowIcon

                                    anchors.centerIn: parent
                                    width: row.sel ? 44 : 27
                                    height: width
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    source: root.iconFor(row.modelData)

                                    Behavior on width { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: rowIcon.status !== Image.Ready
                                    text: root.mode === "windows" ? "󰖯" : "󰀻"
                                    color: row.sel ? Theme.accent : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: row.sel ? 24 : 15
                                }
                            }

                            Column {
                                id: textCol

                                anchors.left: iconWrap.right
                                anchors.leftMargin: row.sel ? 16 : 12
                                anchors.right: rightArea.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Text {
                                    width: parent.width
                                    text: !row.listed ? "" : (root.mode === "windows"
                                        ? (row.modelData.title || "") : (row.modelData.name || ""))
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: row.sel ? 16 : 12
                                    font.bold: row.sel
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    visible: row.sel
                                    opacity: row.sel ? 1 : 0
                                    text: root.detailFor(row.modelData)
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    elide: Text.ElideRight

                                    Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.normal); easing.type: Motion.enter } }
                                }
                            }

                            Row {
                                id: rightArea

                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                Text {
                                    visible: row.sel && root.mode === "apps"
                                        && (root.usage[row.modelData.id || row.modelData.name] || 0) > 0
                                    text: root.mode === "apps"
                                        ? (root.usage[row.modelData.id || row.modelData.name] || 0) + "×" : ""
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                Rectangle {
                                    visible: row.sel
                                    width: launchText.implicitWidth + 16
                                    height: 24
                                    radius: 8
                                    color: Theme.alpha(Theme.accent, 0.14)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.accent, 0.30)

                                    Text {
                                        id: launchText
                                        anchors.centerIn: parent
                                        text: "↵ " + (root.mode === "windows" ? "focus" : "launch")
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }

                                Text {
                                    visible: !row.sel
                                    text: "›"
                                    color: rowHover.hovered ? Theme.accent : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 16
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: row.near
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activate(row.rank)
                        }
                    }
                }
            }

            // empty state on a small glass plate
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.carouselY + root.centerY - 56
                width: 300
                height: 112
                radius: 18
                visible: root.filtered.length === 0
                color: Theme.alpha(Theme.bg, 0.74)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.12)

                Column {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "❀"
                        color: Theme.accent
                        opacity: 0.7
                        font.family: Theme.font
                        font.pixelSize: 32
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.query !== ""
                            ? "no matches for \u201c" + root.query + "\u201d"
                            : (root.mode === "windows" ? "no open windows" : "loading apps…")
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                }
            }

            // floating footer pill
            Rectangle {
                x: 24
                y: root.panelH - 46
                width: root.panelW - 48
                height: 34
                radius: 12
                color: Theme.alpha(Theme.bg, 0.72)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.11)

                MouseArea { anchors.fill: parent }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 14

                    Text {
                        Layout.fillWidth: true
                        text: root.mode === "windows"
                            ? "↑↓ / scroll turn · ↵ focus · Tab apps · esc"
                            : "↑↓ / scroll turn · ↵ launch · Tab windows · esc"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                    Text {
                        text: root.shownCount > 0
                            ? (root.selected + 1) + " / " + root.shownCount
                                + (root.filtered.length > root.shownCount ? " · " + root.filtered.length : "")
                            : "0 / 0"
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
            if (Preview.active && Preview.kind === "launcher")
                root.openWith(Preview.mode === "windows" ? "windows" : "apps", true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

}
