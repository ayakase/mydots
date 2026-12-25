// layouts/launchers/grid/Launcher.qml — "Sticker sheet" grid launcher.
//
// A floating sticker sheet over the wallpaper (no dialog card or scrim):
// every app is a slightly rotated sticker held by a strip of coloured tape.
// Hovering lifts and straightens a sticker, the selected one gets an accent
// ring + name pill, and a floating info strip shows its description + usage.
// Still a 4×4 grid for keyboard arrows.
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
    readonly property int panelH: 640
    readonly property int maxVisible: 16
    readonly property int cols: 4

    readonly property real nodeW: 132
    readonly property real nodeH: 118
    readonly property real colStep: 136
    readonly property real rowStep: 118
    readonly property real gridX: (root.panelW - (3 * root.colStep + root.nodeW)) / 2
    readonly property real gridY: 88
    readonly property real centerX: root.panelW / 2
    readonly property real centerY: 330

    property string mode: "apps"
    property bool hosted: true
    property bool previewOn: false
    property bool hoverReady: false

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()
    property int hoverIndex: -1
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

    function stickerTilt(index) {
        return ((index * 43) % 9) - 4
    }

    function tapeColor(index) {
        const palette = [Theme.accent, Theme.teal, Theme.yellow]
        return Theme.alpha(palette[index % palette.length], 0.55)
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

    function detailText(e) {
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

    function openWith(m, preview) {
        root.previewOn = !!preview
        root.mode = m
        root.query = ""
        root.hoverReady = false
        root.hoverIndex = -1
        input.text = ""
        root.refresh(false, true)
        life.show()
        if (!root.previewOn) {
            input.forceActiveFocus()
            focusTimer.restart()
        }
        hoverTimer.restart()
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

    Timer {
        id: hoverTimer
        interval: Motion.hoverSelect
        onTriggered: {
            root.hoverReady = true
            if (root.hoverIndex >= 0 && root.hoverIndex < root.shownCount)
                root.selected = root.hoverIndex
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
        root.hoverReady = false
        root.hoverIndex = -1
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
        Shortcut { sequence: "Up"; onActivated: root.moveSel(-root.cols) }
        Shortcut { sequence: "Down"; onActivated: root.moveSel(root.cols) }
        Shortcut { sequence: "PageUp"; onActivated: root.moveSel(-8) }
        Shortcut { sequence: "PageDown"; onActivated: root.moveSel(8) }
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
            y: Math.max(12, Math.round((parent.height - root.panelH) / 2) - 24)
            opacity: life.progress
            scale: 0.94 + 0.06 * life.progress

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
                y: 22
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
                        text: root.mode === "windows" ? "󰖯" : "󰍉"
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

                    Keycap { label: "esc" }
                }
            }

            // ── sticker grid ─────────────────────────────────────────────
            Repeater {
                model: root.allEntries

                delegate: Item {
                    id: node

                    required property int index
                    required property var modelData

                    readonly property int rank: root.filtered.indexOf(node.modelData)
                    readonly property bool shown: node.rank >= 0 && node.rank < root.maxVisible
                    readonly property bool sel: node.shown && node.rank === root.selected
                    readonly property int col: node.rank % root.cols
                    readonly property int row: Math.floor(node.rank / root.cols)
                    readonly property real tilt: root.stickerTilt(node.index)
                    readonly property bool hoveredNow: nodeHover.hovered && node.shown

                    property bool armed: false

                    width: root.nodeW
                    height: root.nodeH
                    z: node.sel ? 20 : (node.hoveredNow ? 12 : (node.shown ? 2 : 0))

                    x: !node.armed || !node.shown
                        ? root.centerX - width / 2
                        : root.gridX + node.col * root.colStep
                    y: !node.armed || !node.shown
                        ? root.centerY - height / 2
                        : root.gridY + node.row * root.rowStep

                    opacity: node.armed && node.shown ? 1 : 0
                    scale: !node.armed ? 0.55 : (node.hoveredNow ? 1.04 : 1.0)

                    Behavior on x { NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter } }
                    Behavior on y { NumberAnimation { duration: Motion.dur(Motion.slide); easing.type: Motion.enter } }
                    Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.normal); easing.type: Motion.enter } }
                    Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }

                    Timer {
                        interval: Motion.stagger + Math.min(node.index, root.maxVisible) * Motion.staggerStep
                        running: true
                        onTriggered: node.armed = true
                    }

                    HoverHandler {
                        id: nodeHover
                        enabled: node.shown
                        onHoveredChanged: {
                            if (hovered && node.shown) {
                                if (root.hoverReady) root.selected = node.rank
                                else root.hoverIndex = node.rank
                            }
                        }
                    }

                    // sticker + tape, tilted until hovered or selected
                    Item {
                        id: stickerWrap

                        x: (parent.width - 88) / 2
                        y: 4 - (node.hoveredNow || node.sel ? 3 : 0)
                        width: 88
                        height: 88
                        rotation: (node.hoveredNow || node.sel) ? 0 : node.tilt

                        Behavior on rotation { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                        Behavior on y { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }

                        // accent halo around the selected sticker
                        Rectangle {
                            visible: node.sel
                            anchors.fill: parent
                            anchors.margins: -7
                            radius: 33
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.alpha(Theme.accent, 0.46)

                            SequentialAnimation on opacity {
                                running: node.sel && !Motion.reduced
                                loops: Animation.Infinite
                                NumberAnimation { from: 0.30; to: 0.85; duration: 1000; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 0.85; to: 0.30; duration: 1000; easing.type: Easing.InOutSine }
                            }
                        }

                        // soft offset shadow under the sticker
                        Rectangle {
                            x: 2
                            y: 5
                            width: parent.width
                            height: parent.height
                            radius: 25
                            color: "#55000000"
                        }

                        // washi tape strip holding the sticker
                        Rectangle {
                            x: parent.width / 2 - 18
                            y: -8
                            width: 36
                            height: 14
                            radius: 2.5
                            color: root.tapeColor(node.index)
                            opacity: 0.9

                            Rectangle {
                                x: 4
                                y: parent.height / 2 - 0.5
                                width: parent.width - 8
                                height: 1
                                color: Theme.alpha(Theme.bg, 0.28)
                            }
                        }

                        Rectangle {
                            id: tile

                            anchors.centerIn: parent
                            width: 88
                            height: 88
                            radius: 25
                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: Theme.mix(Theme.cardTop, Theme.accent,
                                        node.sel ? 0.30 : (node.hoveredNow ? 0.20 : 0.08))
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Theme.mix(Theme.cardBottom, Theme.accent,
                                        node.sel ? 0.12 : 0.02)
                                }
                            }
                            border.width: node.sel ? 2 : (node.hoveredNow ? 1.5 : 1)
                            border.color: node.sel
                                ? Theme.accent
                                : (node.hoveredNow
                                    ? Theme.accentSoft
                                    : Theme.alpha(Theme.fg, 0.14))
                            scale: node.sel ? 1.08 : (node.hoveredNow ? 1.04 : 1.0)

                            Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.card); easing.type: Motion.enter } }
                            Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                            // gloss cap
                            Rectangle {
                                x: 10
                                y: 8
                                width: 42
                                height: 18
                                radius: 9
                                color: Theme.alpha(Theme.fg, 0.07)
                                rotation: -12
                            }

                            Image {
                                id: nodeIcon

                                anchors.centerIn: parent
                                width: 48
                                height: 48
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
                    }

                    // floating name pill (dark glass, accent when selected)
                    Item {
                        x: 0
                        y: 96
                        width: parent.width
                        height: 20

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 1
                            height: 19
                            width: Math.min(parent.width - 6, nameText.implicitWidth + 16)
                            radius: 9
                            color: node.sel
                                ? Theme.alpha(Theme.accent, 0.30)
                                : Theme.alpha(Theme.bg, 0.66)
                            border.width: 1
                            border.color: node.sel
                                ? Theme.alpha(Theme.accent, 0.55)
                                : Theme.alpha(Theme.fg, 0.12)

                            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                        }

                        Text {
                            id: nameText

                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width - 10)
                            text: !node.shown ? "" : (root.mode === "windows"
                                ? (node.modelData.title || "") : (node.modelData.name || ""))
                            color: node.sel ? Theme.accent : Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.bold: node.sel
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: node.shown
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selected = node.rank
                            root.activate(node.rank)
                        }
                    }
                }
            }

            // empty state message on its own small glass plate
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 270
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

            // floating info bar: selected app detail + footer hints
            Rectangle {
                x: 24
                y: root.panelH - 72
                width: root.panelW - 48
                height: 54
                radius: 15
                color: Theme.alpha(Theme.bg, 0.72)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.11)

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 7
                    anchors.bottomMargin: 7
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        height: 18
                        spacing: 8
                        visible: root.cur !== null

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.detailText(root.cur)
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: root.mode === "apps" && root.cur !== null
                                && (root.usage[root.cur.id || root.cur.name] || 0) > 0
                            text: root.cur && root.mode === "apps"
                                ? "used " + (root.usage[root.cur.id || root.cur.name] || 0) + "×" : ""
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        height: 14
                        spacing: 14

                        Text {
                            Layout.fillWidth: true
                            text: root.mode === "windows"
                                ? "arrows select · ↵ focus · Tab apps · esc"
                                : "arrows select · ↵ launch · Tab windows · esc"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                        Text {
                            text: root.shownCount + " / " + root.filtered.length
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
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
