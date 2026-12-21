// layouts/launchers/grid/Launcher.qml — grid launcher: a card with a search
// field and a 4×4 grid of app tiles.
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

    readonly property int panelW: 600
    readonly property int panelH: 560
    readonly property int maxVisible: 16
    readonly property int cols: 4
    readonly property real tileW: 128
    readonly property real tileH: 104
    readonly property real gridX: (root.panelW - root.cols * root.tileW) / 2
    readonly property real gridY: 92
    readonly property real centerX: root.panelW / 2
    readonly property real centerY: 300

    property string mode: "apps"
    property bool open: false
    property bool previewOn: false
    property bool closing: false
    property bool overlayIn: false
    property bool panelIn: false
    property bool hoverReady: false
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
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        root.hoverReady = false
        root.hoverIndex = -1
        input.text = ""
        root.refresh(false, true)
        if (!root.previewOn) {
            input.forceActiveFocus()
            focusTimer.restart()
        }
        hoverTimer.restart()
        panelTimer.restart()
    }

    function dismiss() {
        if (!root.open && !root.closing) return
        root.closing = true
        root.previewOn = false
        root.open = false
        root.panelIn = false
        overlayOutTimer.restart()
        closeTimer.restart()
        root.query = ""
        input.text = ""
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
        usageSave.command = ["sh", "-c",
            "mkdir -p \"$HOME/.local/state/mydots\" && printf '%s' \"$1\" > \"$HOME/.local/state/mydots/launcher-usage.json\"",
            "sh", JSON.stringify(next)]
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

    IpcHandler {
        target: "launcher"
        function apps() { root.openWith("apps") }
        function windows() { root.openWith("windows") }
        function toggle() { root.open ? root.dismiss() : root.openWith("apps") }
        function dismiss() { root.dismiss() }
        function state(): string {
            return JSON.stringify({ open: root.open, mode: root.mode, selected: root.selected,
                                    count: root.filtered.length })
        }
    }

    Process {
        id: usageLoad
        command: ["sh", "-c", "cat \"$HOME/.local/state/mydots/launcher-usage.json\" 2>/dev/null"]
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
        if (Preview.active && Preview.kind === "launcher")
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
        id: panelTimer
        interval: 120
        onTriggered: if (root.open) root.panelIn = true
    }

    Timer {
        id: overlayOutTimer
        interval: 100
        onTriggered: if (!root.open) root.overlayIn = false
    }

    Timer {
        id: closeTimer
        interval: 260
        onTriggered: root.closing = false
    }

    Timer {
        id: focusTimer
        interval: 70
        onTriggered: {
            if (!root.open) return
            input.forceActiveFocus()
            Qt.inputMethod.reset()
        }
    }

    Timer {
        id: hoverTimer
        interval: 240
        onTriggered: {
            root.hoverReady = true
            if (root.hoverIndex >= 0 && root.hoverIndex < root.shownCount)
                root.selected = root.hoverIndex
        }
    }

    PanelWindow {
        id: win

        visible: root.open || root.closing
        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: (root.previewOn || root.closing) ? WlrLayer.Top : WlrLayer.Overlay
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

        // fullscreen dim: fades in first, never scales with the card
        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: root.overlayIn ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: panel

            width: root.panelW
            height: root.panelH
            x: Math.round((parent.width - root.panelW) / 2)
            y: Math.max(12, Math.round((parent.height - root.panelH) / 2) - 24)
            radius: 28
            clip: true
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.cardTop, 0.85)

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
                GradientStop { position: 0.55; color: Theme.mix(Theme.cardTop, Theme.accent, 0.12) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
            }

            opacity: root.panelIn ? 1 : 0
            scale: root.panelIn ? 1 : 0.94

            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 190 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.panelIn ? 220 : 130; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            // glossy top sheen (rounded to the card silhouette)
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: parent.radius - 1
                opacity: 0.75
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.90) }
                    GradientStop { position: Math.min(1.0, 120 / Math.max(1, panel.height - 2)); color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                }
            }

            // ── search bar ───────────────────────────────────────────────
            Rectangle {
                id: searchBar

                x: 24
                y: 22
                width: root.panelW - 48
                height: 46
                radius: 23
                color: Theme.alpha(Theme.cardTop, 0.72)
                border.width: 1
                border.color: input.activeFocus ? Theme.accent : Theme.alpha(Theme.cardTop, 0.92)

                Behavior on border.color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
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

            // ── app grid ─────────────────────────────────────────────────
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

                    property bool armed: false

                    width: root.tileW
                    height: root.tileH
                    z: node.sel ? 20 : (node.shown ? 2 : 0)

                    x: !node.armed || !node.shown
                        ? root.centerX - width / 2
                        : root.gridX + node.col * root.tileW
                    y: !node.armed || !node.shown
                        ? root.centerY - height / 2
                        : root.gridY + node.row * root.tileH

                    opacity: node.armed && node.shown ? 1 : 0
                    scale: !node.armed ? 0.7 : (node.shown ? (node.sel ? 1.06 : 1) : 0.65)

                    Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    Timer {
                        interval: 16 + Math.min(node.index, root.maxVisible) * 12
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

                    Rectangle {
                        id: tile

                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 0
                        width: 84
                        height: 84
                        radius: 22
                        color: node.sel
                            ? Theme.alpha(Theme.accent, 0.26)
                            : (nodeHover.hovered
                                ? Theme.alpha(Theme.cardTop, 0.70)
                                : Theme.alpha(Theme.cardTop, 0.45))
                        border.width: node.sel ? 2 : 1
                        border.color: node.sel ? Theme.accent : Theme.alpha(Theme.cardTop, 0.90)

                        Behavior on color { ColorAnimation { duration: 150 } }

                        // tiny gloss cap
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 3
                            height: 30
                            radius: 19
                            color: Theme.alpha(Theme.cardTop, 0.35)
                        }

                        Image {
                            id: nodeIcon

                            anchors.centerIn: parent
                            width: 42
                            height: 42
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
                            font.pixelSize: 20
                        }
                    }

                    Text {
                        y: 88
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: !node.shown ? "" : (root.mode === "windows"
                            ? (node.modelData.title || "") : (node.modelData.name || ""))
                        color: node.sel ? Theme.fg : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                        font.bold: node.sel
                        elide: Text.ElideRight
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

            // empty state
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 250
                width: 320
                spacing: 10
                visible: root.filtered.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰍉"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 36
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.query !== ""
                        ? "no matches for \u201c" + root.query + "\u201d"
                        : (root.mode === "windows" ? "no open windows" : "loading apps…")
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            }

            // footer hints
            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.panelH - 34
                spacing: 14

                Text {
                    text: root.mode === "windows"
                        ? "arrows select · ↵ focus · Tab apps · esc"
                        : "arrows select · ↵ launch · Tab windows · esc"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                }
                Text {
                    text: root.shownCount + " / " + root.filtered.length
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 10
                }
            }
        }
    }
    Connections {
        target: Preview
        function onChanged() {
            if (Preview.active && Preview.kind === "launcher")
                root.openWith(Preview.mode === "windows" ? "windows" : "apps", true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

}
