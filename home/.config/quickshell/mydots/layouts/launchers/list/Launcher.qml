// layouts/launchers/list/Launcher.qml — list launcher: a soft card with a
// vertical list of apps, drifting petals and an accent selection petal.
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

    readonly property int panelW: 580
    readonly property int panelH: 700
    readonly property int maxVisible: 16
    readonly property real rowH: 36
    readonly property real listX: 20
    readonly property real listY: 82
    readonly property real listW: root.panelW - 40
    readonly property real listH: root.maxVisible * root.rowH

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
        Shortcut { sequence: "Up"; onActivated: root.moveSel(-1) }
        Shortcut { sequence: "Down"; onActivated: root.moveSel(1) }
        Shortcut { sequence: "PageUp"; onActivated: root.moveSel(-6) }
        Shortcut { sequence: "PageDown"; onActivated: root.moveSel(6) }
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
            radius: 26
            clip: true
            color: Theme.bg
            border.width: 1
            border.color: Theme.accentSoft

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
                GradientStop { position: 0.55; color: Theme.mix(Theme.cardTop, Theme.accent, 0.10) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
            }

            opacity: root.panelIn ? 1 : 0
            scale: root.panelIn ? 1 : 0.94
            y: (Math.max(12, Math.round((parent.height - root.panelH) / 2) - 24)) + (root.panelIn ? 0 : 14)

            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 200 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.panelIn ? 240 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: root.panelIn ? 240 : 130; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            // drifting petals behind the content
            Repeater {
                model: [
                    { px: 14, py: 150, r: 24, s: 8 },
                    { px: 548, py: 238, r: -32, s: 7 },
                    { px: 16, py: 430, r: 48, s: 7 },
                    { px: 542, py: 520, r: -18, s: 8 },
                    { px: 518, py: 630, r: 18, s: 8 }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: modelData.s
                    height: modelData.s * 0.62
                    radius: height / 2
                    color: Theme.accent
                    opacity: 0.35
                    x: modelData.px
                    rotation: modelData.r

                    SequentialAnimation on y {
                        running: true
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

            // ── search bar ───────────────────────────────────────────────
            Rectangle {
                id: searchBar

                x: 20
                y: 20
                width: root.panelW - 40
                height: 46
                radius: 16
                color: Theme.alpha(Theme.cardTop, 0.90)
                border.width: 1
                border.color: input.activeFocus ? Theme.accent : Theme.accentSoft

                Behavior on border.color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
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

            // ── app list ─────────────────────────────────────────────────
            Item {
                id: listArea

                x: root.listX
                y: root.listY
                width: root.listW
                height: root.listH
                clip: true

                Repeater {
                    model: root.allEntries

                    delegate: Item {
                        id: row

                        required property int index
                        required property var modelData

                        readonly property int rank: root.filtered.indexOf(row.modelData)
                        readonly property bool shown: row.rank >= 0 && row.rank < root.maxVisible
                        readonly property bool sel: row.shown && row.rank === root.selected

                        property bool armed: false

                        width: listArea.width
                        height: root.rowH
                        z: row.sel ? 5 : 1

                        y: !row.armed || !row.shown
                            ? listArea.height / 2 - root.rowH / 2
                            : row.rank * root.rowH
                        opacity: row.armed && row.shown ? 1 : 0
                        scale: !row.armed ? 0.7 : (row.shown ? 1 : 0.8)

                        Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Timer {
                            interval: 16 + Math.min(row.index, root.maxVisible) * 12
                            running: true
                            onTriggered: row.armed = true
                        }

                        HoverHandler {
                            id: rowHover
                            enabled: row.shown
                            onHoveredChanged: {
                                if (hovered && row.shown) {
                                    if (root.hoverReady) root.selected = row.rank
                                    else root.hoverIndex = row.rank
                                }
                            }
                        }

                        Rectangle {
                            id: rowBg

                            x: 0
                            y: 1
                            width: parent.width
                            height: root.rowH - 2
                            radius: 12
                            color: row.sel
                                ? Theme.chip
                                : (rowHover.hovered ? Theme.alpha(Theme.accent, 0.07) : "transparent")
                            border.width: row.sel ? 1 : 0
                            border.color: Theme.accentSoft

                            Behavior on color { ColorAnimation { duration: 130 } }

                            // selected petal marker
                            Rectangle {
                                visible: row.sel
                                x: 6
                                y: parent.height / 2 - 7
                                width: 14
                                height: 14
                                radius: 7
                                color: Theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "❀"
                                    color: Theme.on
                                    font.family: Theme.font
                                    font.pixelSize: 8
                                }
                            }

                            Image {
                                id: rowIcon

                                x: 28
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                source: root.iconFor(row.modelData)
                            }

                            Text {
                                x: 28
                                anchors.verticalCenter: parent.verticalCenter
                                visible: rowIcon.status !== Image.Ready
                                text: root.mode === "windows" ? "󰖯" : "󰀻"
                                color: row.sel ? Theme.accent : Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 14
                            }

                            Text {
                                anchors.left: rowIcon.right
                                anchors.leftMargin: 10
                                anchors.right: sub.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: !row.shown ? "" : (root.mode === "windows"
                                    ? (row.modelData.title || "") : (row.modelData.name || ""))
                                color: row.sel ? Theme.fg : Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: row.sel
                                elide: Text.ElideRight
                            }

                            Text {
                                id: sub

                                anchors.right: countLabel.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, 170)
                                horizontalAlignment: Text.AlignRight
                                text: !row.shown ? "" : (root.mode === "windows"
                                    ? root.appClass(row.modelData)
                                    : (row.modelData.genericName || row.modelData.comment || ""))
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            Text {
                                id: countLabel

                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.shown && root.mode === "apps" &&
                                         (root.usage[row.modelData.id || row.modelData.name] || 0) > 0
                                text: row.shown && root.mode === "apps"
                                    ? (root.usage[row.modelData.id || row.modelData.name] || 0) + "×" : ""
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: row.shown
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selected = row.rank
                                root.activate(row.rank)
                            }
                        }
                    }
                }
            }

            // empty state
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 300
                width: 320
                spacing: 10
                visible: root.filtered.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "❀"
                    color: Theme.accent
                    opacity: 0.5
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
                        ? "↑↓ select · ↵ focus · Tab apps · esc"
                        : "↑↓ select · ↵ launch · Tab windows · esc"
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
