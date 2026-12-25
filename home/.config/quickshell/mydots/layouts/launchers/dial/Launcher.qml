// Launcher.qml — compact radial dial launcher.
// Apps orbit a central readout on a floating ring. Arrow keys rotate the ring
// to change the keyboard selection; hovering an app only highlights / lifts it
// and clicking launches it directly, so the ring never spins under the cursor.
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

    readonly property int panelW: 640
    readonly property int panelH: 656
    readonly property int maxVisible: 16
    readonly property real ringR: 214
    readonly property real centerX: 320
    readonly property real centerY: 286

    property string mode: "apps"      // apps | windows
    property bool hosted: true
    property bool previewOn: false

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()
    property string query: ""
    property int selected: 0

    property var allEntries: []       // stable pool for the dial delegates
    property var filtered: []         // matches, sorted by popularity
    property var usage: ({})          // app id -> launch count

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

    function openWith(m, preview) {
        root.previewOn = !!preview
        root.mode = m
        root.query = ""
        input.text = ""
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

    Process {
        id: usageSave
        command: []
    }

    Component.onCompleted: {
        root.refresh(false, true)
        usageLoad.running = true
        if (root.hosted && Preview.active && Preview.kind === "launcher")
            root.openWith(Preview.mode === "windows" ? "windows" : "apps", true)
    }

    // apps list may still be loading right after startup
    Timer {
        interval: 300
        repeat: true
        running: root.mode === "apps" && root.allEntries.length === 0
        onTriggered: root.refresh(false, false)
    }

    // keep the window list fresh while the dial is open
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
            // drop any stale IME preedit carried over from the previous window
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

        Shortcut {
            sequence: "Left"
            onActivated: root.moveSel(-1)
        }
        Shortcut {
            sequence: "Right"
            onActivated: root.moveSel(1)
        }
        Shortcut {
            sequence: "Up"
            onActivated: root.moveSel(-1)
        }
        Shortcut {
            sequence: "Down"
            onActivated: root.moveSel(1)
        }
        Shortcut {
            sequence: "PageUp"
            onActivated: root.moveSel(-6)
        }
        Shortcut {
            sequence: "PageDown"
            onActivated: root.moveSel(6)
        }
        Shortcut {
            sequence: "Escape"
            onActivated: root.dismiss()
        }
        Shortcut {
            sequence: "Return"
            onActivated: root.activate(root.selected)
        }
        Shortcut {
            sequence: "Enter"
            onActivated: root.activate(root.selected)
        }
        Shortcut {
            sequence: "Tab"
            onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps")
        }
        Shortcut {
            sequence: "Backtab"
            onActivated: root.setMode(root.mode === "apps" ? "windows" : "apps")
        }

        // no scrim: the ring floats directly over the wallpaper
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        // no card: the dial floats over the wallpaper with a glass lens
        Item {
            id: panel

            width: root.panelW
            height: root.panelH
            x: Math.round((parent.width - root.panelW) / 2)
            y: Math.max(12, Math.round((parent.height - root.panelH) / 2) - 24)

            opacity: life.progress
            scale: 0.96 + 0.04 * life.progress

            // faint dial ring
            Rectangle {
                x: root.centerX - root.ringR
                y: root.centerY - root.ringR
                width: root.ringR * 2
                height: root.ringR * 2
                radius: root.ringR
                color: "transparent"
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.34)
            }

            // ── central readout ──────────────────────────────────────────
            Item {
                x: root.centerX - 170
                y: root.centerY - 44
                width: 340
                height: 88
                visible: root.cur !== null
                opacity: root.cur !== null ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 4
                    width: 84
                    height: 84
                    radius: 25
                    color: "#44000000"
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 84
                    height: 84
                    radius: 25
                    color: Theme.alpha(Theme.bg, 0.78)
                    border.width: 1
                    border.color: Theme.alpha(Theme.accent, 0.66)

                    Image {
                        id: centerIcon

                        anchors.centerIn: parent
                        width: 46
                        height: 46
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: root.iconFor(root.cur)
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: centerIcon.status !== Image.Ready
                        text: root.mode === "windows" ? "󰖯" : "󰀻"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 27
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 100
                    width: 360
                    spacing: 6

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, nameChipText.implicitWidth + 26)
                        height: nameChipText.implicitHeight + 10

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: Theme.alpha(Theme.bg, 0.76)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.15)
                        }

                        Text {
                            id: nameChipText

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 330)
                            horizontalAlignment: Text.AlignHCenter
                            text: !root.cur ? "" : (root.mode === "windows"
                                ? (root.cur.title || "") : (root.cur.name || ""))
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 17
                            font.bold: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: subChipText.text !== ""
                        width: Math.min(parent.width, subChipText.implicitWidth + 20)
                        height: subChipText.implicitHeight + 6

                        Rectangle {
                            anchors.fill: parent
                            radius: 9
                            color: Theme.alpha(Theme.bg, 0.66)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.10)
                        }

                        Text {
                            id: subChipText

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 320)
                            horizontalAlignment: Text.AlignHCenter
                            text: !root.cur ? "" : (root.mode === "windows"
                                ? (root.appClass(root.cur) || "")
                                : (root.cur.genericName || root.cur.comment || ""))
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.cur !== null
                        width: launchRow.implicitWidth + 22
                        height: 26
                        radius: 9
                        color: Theme.alpha(Theme.accent, 0.30)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.55)

                        Row {
                            id: launchRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "↵"
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.mode === "windows" ? "focus" : "launch"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 10
                                font.bold: true
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.cur !== null && root.mode === "apps" &&
                                         (root.usage[root.cur.id || root.cur.name] || 0) > 0
                                text: root.cur && root.mode === "apps"
                                    ? (root.usage[root.cur.id || root.cur.name] || 0) + "×" : ""
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                        }
                    }
                }
            }

            // empty state on a small glass plate
            Rectangle {
                x: root.centerX - 150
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

            // ── dial ─────────────────────────────────────────────────────
            Repeater {
                model: root.allEntries

                delegate: Item {
                    id: node

                    required property int index
                    required property var modelData

                    readonly property int rank: root.filtered.indexOf(node.modelData)
                    readonly property bool shown: node.rank >= 0 && node.rank < root.maxVisible
                    readonly property bool sel: node.shown && node.rank === root.selected
                    readonly property real step: 360 / Math.max(1, root.shownCount)
                    readonly property real angDeg: -90 + (node.rank - root.selected) * node.step
                    readonly property real angRad: node.angDeg * Math.PI / 180

                    property bool armed: false
                    readonly property bool hoveredNow: nodeHover.hovered && node.shown

                    width: 80
                    height: 80
                    z: node.sel ? 20 : (node.hoveredNow ? 12 : (node.shown ? 2 : 0))

                    x: !node.armed || !node.shown
                        ? root.centerX - width / 2
                        : root.centerX + Math.cos(node.angRad) * root.ringR - width / 2
                    y: !node.armed || !node.shown
                        ? root.centerY - height / 2
                        : root.centerY + Math.sin(node.angRad) * root.ringR - height / 2

                    opacity: node.armed && node.shown ? 1 : 0
                    scale: !node.armed ? 0.4
                        : (node.shown ? (node.sel ? 1.10 : (node.hoveredNow ? 1.06 : 1)) : 0.4)

                    Behavior on x {
                        NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter }
                    }
                    Behavior on y {
                        NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter }
                    }

                    Timer {
                        interval: Motion.stagger + Math.min(node.index, root.maxVisible) * Motion.staggerStep
                        running: true
                        onTriggered: node.armed = true
                    }

                    HoverHandler {
                        id: nodeHover
                        enabled: node.shown
                    }

                    // soft shadow so glass tiles read on any wallpaper
                    Rectangle {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 4
                        width: 72
                        height: 72
                        radius: 20
                        color: "#44000000"
                    }

                    Rectangle {
                        id: tile

                        anchors.centerIn: parent
                        width: 72
                        height: 72
                        radius: 20
                        color: node.sel
                            ? Theme.alpha(Theme.accent, 0.38)
                            : (node.hoveredNow
                                ? Theme.alpha(Theme.accent, 0.30)
                                : Theme.alpha(Theme.bg, 0.78))
                        border.width: node.sel ? 1.5 : (node.hoveredNow ? 1.3 : 1)
                        border.color: node.sel
                            ? Theme.alpha(Theme.accent, 0.90)
                            : (node.hoveredNow
                                ? Theme.alpha(Theme.accent, 0.72)
                                : Theme.alpha(Theme.fg, 0.18))

                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                        Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                        Image {
                            id: nodeIcon

                            anchors.centerIn: parent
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
                            font.pixelSize: 26
                        }
                    }

                    // subtle breathing ring on the selected node
                    Rectangle {
                        visible: node.sel
                        anchors.fill: tile
                        anchors.margins: -5
                        radius: 25
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.5)

                        SequentialAnimation on opacity {
                            running: node.sel && !Motion.reduced
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.25; to: 0.85; duration: 1000; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.85; to: 0.25; duration: 1000; easing.type: Easing.InOutSine }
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

            // ── search bar ───────────────────────────────────────────────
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
