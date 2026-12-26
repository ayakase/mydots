// layouts/launchers/spiral/Launcher.qml — "Spiral" galaxy launcher.
//
// Apps wind outward from a central eye along two dotted spiral arms (one
// clockwise, one counter-clockwise). The selected app sits at the eye; the
// rest step out along the arms, shrinking and fading with distance. Keyboard
// or the wheel moves the eye along the spiral so the arms turn around it.
// Hover only highlights a node; click launches it directly. No dialog card,
// no scrim, no drop shadows.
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

    readonly property int panelW: 680
    readonly property int panelH: 700
    readonly property int maxVisible: 16
    readonly property real centerX: 340
    readonly property real centerY: 330
    readonly property int maxArmK: 4
    readonly property real armR0: 108
    readonly property real armDR: 49

    property string mode: "apps"      // apps | windows
    property bool hosted: true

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

    // faint dotted spiral guide (two arms, 180° apart)
    readonly property var guideDots: {
        const out = []
        for (let arm = 0; arm < 2; ++arm) {
            for (let i = 0; i < 20; ++i) {
                const t = i / 19 * root.maxArmK
                const r = 86 + t * root.armDR
                let a = (-150 + t * 34) * Math.PI / 180
                if (arm === 1) a += Math.PI
                out.push({
                    x: root.centerX + Math.cos(a) * r,
                    y: root.centerY + Math.sin(a) * r,
                    o: 0.42 * (1 - t / 5.6)
                })
            }
        }
        return out
    }

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function phaseFor(rank) {
        const n = root.shownCount
        if (n <= 1) return 0
        return root.mod(rank - root.selected + n / 2, n) - n / 2
    }

    function isNodeVisible(phase) {
        return Math.abs(phase) <= root.maxArmK + 1.001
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
        Shortcut { sequence: "Up"; onActivated: root.moveSel(-1) }
        Shortcut { sequence: "Down"; onActivated: root.moveSel(1) }
        Shortcut { sequence: "PageUp"; onActivated: root.moveSel(-6) }
        Shortcut { sequence: "PageDown"; onActivated: root.moveSel(6) }
        Shortcut { sequence: "Escape"; onActivated: root.dismiss() }
        Shortcut { sequence: "Return"; onActivated: root.activate(root.selected) }
        Shortcut { sequence: "Enter"; onActivated: root.activate(root.selected) }
        Shortcut { sequence: "Tab"; onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps") }
        Shortcut { sequence: "Backtab"; onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps") }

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
            scale: 0.94 + 0.06 * life.progress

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

            // ── dotted spiral guide ─────────────────────────────────────
            Repeater {
                model: root.guideDots
                delegate: Rectangle {
                    required property var modelData
                    x: modelData.x - width / 2
                    y: modelData.y - height / 2
                    width: 4
                    height: 4
                    radius: 2
                    color: Theme.alpha(Theme.accent, modelData.o)
                }
            }

            // ── selected app readout at the top ─────────────────────────
            Item {
                x: root.centerX - 200
                y: 10
                width: 400
                height: 78
                visible: root.cur !== null
                opacity: root.cur !== null ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: Theme.alpha(Theme.bg, 0.74)
                    border.width: 1
                    border.color: Theme.alpha(Theme.fg, 0.12)
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 36
                    spacing: 3

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: !root.cur ? "" : (root.mode === "windows"
                            ? (root.cur.title || "") : (root.cur.name || ""))
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 18
                        font.bold: true
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.detailFor(root.cur)
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Rectangle {
                            height: 22
                            width: hintRow.implicitWidth + 18
                            radius: 8
                            color: Theme.alpha(Theme.accent, 0.28)
                            border.width: 1
                            border.color: Theme.alpha(Theme.accent, 0.52)

                            Row {
                                id: hintRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "↵"
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.mode === "windows" ? "focus" : "launch"
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        Rectangle {
                            visible: root.cur !== null && root.mode === "apps"
                                && (root.usage[root.cur.id || root.cur.name] || 0) > 0
                            height: 22
                            width: usedLabel.implicitWidth + 16
                            radius: 8
                            color: Theme.alpha(Theme.fg, 0.06)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.12)

                            Text {
                                id: usedLabel
                                anchors.centerIn: parent
                                text: root.cur && root.mode === "apps"
                                    ? (root.usage[root.cur.id || root.cur.name] || 0) + "× used" : ""
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                        }
                    }
                }
            }

            // ── spiral nodes ────────────────────────────────────────────
            Repeater {
                model: root.allEntries

                delegate: Item {
                    id: node

                    required property int index
                    required property var modelData

                    readonly property int rank: root.filtered.indexOf(node.modelData)
                    readonly property bool listed: node.rank >= 0 && node.rank < root.maxVisible
                    readonly property real phase: node.listed ? root.phaseFor(node.rank) : 99
                    readonly property bool sel: node.listed && Math.abs(node.phase) < 0.001
                    readonly property int armK: Math.max(0, Math.abs(node.phase) - 1)
                    readonly property bool shown: node.listed
                        && (node.sel || (Math.abs(node.phase) >= 1 && root.isNodeVisible(node.phase)))
                    readonly property real radius: node.sel ? 0 : root.armR0 + node.armK * root.armDR
                    readonly property real angleDeg: -150 + node.armK * 34
                        + (node.phase < 0 ? 180 : 0)
                    readonly property real angleRad: node.angleDeg * Math.PI / 180
                    readonly property real tileSize: node.sel ? 92
                        : Math.max(44, 60 - node.armK * 3)
                    readonly property bool hoveredNow: nodeHover.hovered && node.shown

                    property bool armed: false

                    width: 100
                    height: 100
                    z: node.sel ? 30 : (node.hoveredNow ? 22 : (12 - node.armK))
                    x: !node.armed || !node.shown
                        ? root.centerX - width / 2
                        : root.centerX + Math.cos(node.angleRad) * node.radius - width / 2
                    y: !node.armed || !node.shown
                        ? root.centerY - height / 2
                        : root.centerY + Math.sin(node.angleRad) * node.radius - height / 2
                    visible: node.shown
                    opacity: !node.armed ? 0 : (node.sel ? 1 : Math.max(0.24, 0.96 - node.armK * 0.16))

                    Behavior on x { NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter } }
                    Behavior on y { NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter } }
                    Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }

                    Timer {
                        interval: Motion.stagger + Math.min(node.index, root.maxVisible) * Motion.staggerStep
                        running: true
                        onTriggered: node.armed = true
                    }

                    HoverHandler {
                        id: nodeHover
                        enabled: node.shown
                    }

                    Rectangle {
                        id: tile

                        anchors.centerIn: parent
                        width: node.tileSize
                        height: width
                        radius: node.sel ? 27 : Math.round(node.tileSize * 0.30)
                        color: node.sel
                            ? Theme.alpha(Theme.accent, 0.38)
                            : (node.hoveredNow
                                ? Theme.alpha(Theme.accent, 0.30)
                                : Theme.alpha(Theme.bg, 0.78))
                        border.width: node.sel ? 1.5 : (node.hoveredNow ? 1.4 : 1)
                        border.color: node.sel
                            ? Theme.alpha(Theme.accent, 0.92)
                            : (node.hoveredNow
                                ? Theme.alpha(Theme.accent, 0.72)
                                : Theme.alpha(Theme.fg, 0.18))
                        scale: node.sel ? 1.05 : (node.hoveredNow ? 1.10 : 1.0)

                        Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                        Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                        Image {
                            id: nodeIcon

                            anchors.centerIn: parent
                            width: node.sel ? 50 : Math.round(node.tileSize * 0.62)
                            height: width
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
                            font.pixelSize: node.sel ? 24 : 17
                        }
                    }

                    // breathing focus ring on the eye
                    Rectangle {
                        visible: node.sel
                        anchors.centerIn: tile
                        width: tile.width + 12
                        height: tile.height + 12
                        radius: tile.radius + 6
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.48)

                        SequentialAnimation on opacity {
                            running: node.sel && !Motion.reduced
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.20; to: 0.80; duration: 1100; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.80; to: 0.20; duration: 1100; easing.type: Easing.InOutSine }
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

            // ── empty state ─────────────────────────────────────────────
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.centerY - 56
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
                        text: "󰍉"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 30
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

            // ── search bar ──────────────────────────────────────────────
            Rectangle {
                id: searchBar

                x: 24
                y: root.panelH - 24 - 48
                width: root.panelW - 48
                height: 48
                radius: 14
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
                            text: root.mode === "windows" ? "filter windows…" : "filter apps…"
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

                    Keycap { label: "esc" }
                }
            }
        }
    }
}
