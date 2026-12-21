// Launcher.qml — app and window finder, command-palette style.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    property string mode: "apps"      // apps | windows
    property bool open: false
    property bool closing: false
    property string query: ""
    property int selected: 0
    property var entries: []
    property var usage: ({})          // app id -> launch count

    readonly property var cur: (root.selected >= 0 && root.selected < root.entries.length)
        ? root.entries[root.selected] : null

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    readonly property var metaRows: {
        const c = root.cur
        if (!c) return []
        if (root.mode === "windows") {
            const wsObj = c.workspace
            const ws = wsObj ? (wsObj.name || String(wsObj.id)) : "—"
            return [
                { label: "CLASS", value: root.appClass(c) || "—" },
                { label: "WORKSPACE", value: ws },
                { label: "ADDRESS", value: (c.address || "—").slice(0, 12) }
            ]
        }
        return [
            { label: "COMMAND", value: c.execString || (c.command || []).join(" ") || "—" },
            { label: "DESKTOP ID", value: c.id || "—" }
        ]
    }

    function appClass(t) {
        if (!t) return ""
        return (t.lastIpcObject && t.lastIpcObject.class) || t.appId || ""
    }

    function scoreOf(e) {
        return root.usage[e.id || e.name] || 0
    }

    function refresh() {
        const q = root.query.trim().toLowerCase()

        if (root.mode === "windows") {
            let list = Hyprland.toplevels.values.filter(t => t.title && t.title.length > 0)
            if (q) list = list.filter(t => (t.title + " " + root.appClass(t)).toLowerCase().includes(q))
            list = list.slice().sort((a, b) => {
                if (!!b.activated !== !!a.activated) return b.activated ? 1 : -1
                return (a.title || "").localeCompare(b.title || "")
            })
            root.entries = list
        } else {
            let list = DesktopEntries.applications.values.filter(e => !e.noDisplay)
            if (q) {
                list = list.filter(e => ((e.name || "") + " " + (e.genericName || "") + " " +
                                         (e.comment || "") + " " + (e.id || "")).toLowerCase().includes(q))
            }
            list = list.slice().sort((a, b) => {
                const d = root.scoreOf(b) - root.scoreOf(a)
                return d !== 0 ? d : (a.name || "").localeCompare(b.name || "")
            })
            root.entries = list
        }

        root.selected = 0
    }

    function setMode(m) {
        if (root.mode === m) return
        root.mode = m
        root.query = ""
        input.text = ""
        root.refresh()
    }

    function openWith(m) {
        root.mode = m
        root.query = ""
        root.open = true
        root.closing = false
        input.text = ""
        root.refresh()
        input.forceActiveFocus()
        focusTimer.restart()
    }

    function dismiss() {
        root.open = false
        root.closing = true
        closeTimer.restart()
        root.query = ""
        input.text = ""
    }

    function moveSel(delta) {
        if (root.entries.length === 0) return
        root.selected = Math.max(0, Math.min(root.entries.length - 1, root.selected + delta))
        list.positionViewAtIndex(root.selected, ListView.Contain)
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
        const e = root.entries[i]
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
                                    count: root.entries.length })
        }
    }

    Process {
        id: usageLoad
        command: ["sh", "-c", "cat \"$HOME/.local/state/mydots/launcher-usage.json\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(text)
                    if (o && typeof o === "object") root.usage = o
                } catch (e) {}
            }
        }
    }

    Process {
        id: usageSave
        command: []
    }

    Component.onCompleted: usageLoad.running = true

    Timer {
        id: closeTimer
        interval: 140
        onTriggered: root.closing = false
    }

    Timer {
        id: focusTimer
        interval: 70
        onTriggered: {
            if (!root.open) return
            input.forceActiveFocus()
            // drop any stale IME preedit carried over from the previous window
            Qt.inputMethod.reset()
        }
    }

    Timer {
        interval: 300
        repeat: true
        running: root.open && root.mode === "apps" && root.entries.length === 0 && root.query === ""
        onTriggered: root.refresh()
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
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // no visible backdrop; an invisible catcher still closes on outside click
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        Item {
            id: cardWrap

            width: 820
            height: 540
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -24

            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.965

            Behavior on opacity {
                NumberAnimation { duration: root.open ? 160 : 110; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.open ? 210 : 110; easing.type: Easing.OutCubic }
            }

            // soft double halo around the card
            Rectangle {
                anchors.fill: panel
                anchors.margins: -5
                radius: 29
                color: "transparent"
                border.width: 2
                border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.06)
            }
            Rectangle {
                anchors.fill: panel
                anchors.margins: -1
                radius: 25
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.18)
            }

            Rectangle {
                id: panel

                anchors.fill: parent
                radius: 24
                color: Theme.bg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.09)

                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: "#20202c" }
                    GradientStop { position: 0.45; color: "#181821" }
                    GradientStop { position: 1.0; color: "#12121a" }
                }

                // accent hairline on the top edge
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width * 0.46
                    height: 2
                    radius: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.85) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                MouseArea {
                    anchors.fill: parent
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

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // ── header ─────────────────────────────────────────────
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 76

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 18
                            spacing: 14

                            Rectangle {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 42
                                radius: 13
                                color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.30)

                                Text {
                                    anchors.centerIn: parent
                                    text: root.mode === "windows" ? "󰖯" : "󰍉"
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 19
                                }
                            }

                            TextInput {
                                id: input

                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 19
                                selectionColor: Theme.accentSoft
                                selectedTextColor: Theme.on
                                clip: true

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: input.text.length === 0
                                    text: root.mode === "windows" ? "Search open windows…" : "Search apps…"
                                    color: Theme.dim
                                    font: input.font
                                }

                                onTextChanged: {
                                    root.query = text
                                    root.refresh()
                                }

                                onActiveFocusChanged: {
                                    if (activeFocus) Qt.inputMethod.reset()
                                }
                            }

                            // mode switch
                            Rectangle {
                                id: seg

                                Layout.preferredWidth: 178
                                Layout.preferredHeight: 36
                                radius: 12
                                color: Qt.rgba(1, 1, 1, 0.045)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.07)

                                Rectangle {
                                    id: segThumb

                                    width: (seg.width - 6) / 2
                                    height: seg.height - 6
                                    y: 3
                                    x: 3 + (root.mode === "windows" ? width : 0)
                                    radius: 9
                                    color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.20)
                                    border.width: 1
                                    border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.38)

                                    Behavior on x {
                                        NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                                    }
                                }

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 3

                                    Item {
                                        width: parent.width / 2
                                        height: parent.height

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Apps"
                                            color: root.mode === "apps" ? Theme.fg : Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: root.mode === "apps"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setMode("apps")
                                        }
                                    }

                                    Item {
                                        width: parent.width / 2
                                        height: parent.height

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Windows"
                                            color: root.mode === "windows" ? Theme.fg : Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: root.mode === "windows"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setMode("windows")
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.07)
                        }
                    }

                    // ── body: list + preview ───────────────────────────────
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ListView {
                                id: list

                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 8
                                anchors.bottomMargin: 8
                                clip: true
                                spacing: 2
                                model: root.entries
                                currentIndex: root.selected
                                keyNavigationEnabled: false
                                boundsBehavior: Flickable.StopAtBounds
                                highlightFollowsCurrentItem: true
                                highlightMoveDuration: 150
                                highlightResizeDuration: 150

                                highlight: Rectangle {
                                    radius: 14
                                    color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.13)
                                    border.width: 1
                                    border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.30)
                                }

                                delegate: Rectangle {
                                    id: row

                                    required property int index
                                    required property var modelData

                                    readonly property bool current: row.index === root.selected
                                    readonly property int uses: root.mode === "apps"
                                        ? (root.usage[row.modelData.id || row.modelData.name] || 0) : 0
                                    readonly property string sub: root.mode === "windows"
                                        ? ((root.appClass(row.modelData) || "window") +
                                           (row.modelData.workspace ? "  ·  ws " + (row.modelData.workspace.name || row.modelData.workspace.id) : ""))
                                        : (row.modelData.genericName || row.modelData.comment || row.modelData.execString || "")
                                    readonly property string iconName: root.mode === "windows"
                                        ? root.appClass(row.modelData).toLowerCase()
                                        : (row.modelData.icon || "")

                                    width: list.width
                                    height: 58
                                    radius: 14
                                    color: "transparent"

                                    HoverHandler {
                                        id: rowHover
                                        onHoveredChanged: {
                                            if (hovered) root.selected = row.index
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 12
                                        spacing: 12

                                        Rectangle {
                                            Layout.preferredWidth: 38
                                            Layout.preferredHeight: 38
                                            radius: 11
                                            color: row.current
                                                ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.16)
                                                : Qt.rgba(1, 1, 1, 0.05)
                                            border.width: 1
                                            border.color: row.current
                                                ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.34)
                                                : Qt.rgba(1, 1, 1, 0.06)

                                            Image {
                                                id: rowIcon

                                                anchors.centerIn: parent
                                                width: 24
                                                height: 24
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                                source: row.iconName !== ""
                                                    ? Quickshell.iconPath(row.iconName) : ""
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: rowIcon.status !== Image.Ready
                                                text: root.mode === "windows" ? "󰖯" : "󰀻"
                                                color: row.current ? Theme.accent : Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 16
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: root.mode === "windows"
                                                        ? row.modelData.title : row.modelData.name
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 14
                                                    font.bold: row.current
                                                    elide: Text.ElideRight
                                                }

                                                Rectangle {
                                                    visible: row.uses > 0
                                                    Layout.preferredWidth: 5
                                                    Layout.preferredHeight: 5
                                                    radius: 2.5
                                                    color: Theme.accent
                                                    opacity: row.current ? 0.9 : 0.45
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                visible: row.sub !== ""
                                                text: row.sub
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: openHint.implicitWidth + 16
                                            Layout.preferredHeight: 24
                                            radius: 8
                                            color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.16)
                                            opacity: row.current ? 1 : 0

                                            Behavior on opacity {
                                                NumberAnimation { duration: 120 }
                                            }

                                            Text {
                                                id: openHint
                                                anchors.centerIn: parent
                                                text: "↵ open"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activate(row.index)
                                    }
                                }
                            }

                            // slim scrollbar
                            Rectangle {
                                visible: list.contentHeight > list.height
                                width: 3
                                radius: 1.5
                                color: Qt.rgba(1, 1, 1, 0.18)
                                x: list.x + list.width - 4
                                height: Math.max(26, list.height * list.height / list.contentHeight)
                                y: list.y + (list.height - height) *
                                   (list.contentY / Math.max(1, list.contentHeight - list.height))
                            }

                            // empty state
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 10
                                visible: root.entries.length === 0
                                opacity: root.entries.length === 0 ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation { duration: 140 }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "󰍉"
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 34
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.query !== ""
                                        ? "No matches for \u201c" + root.query + "\u201d"
                                        : (root.mode === "windows" ? "No open windows" : "Loading apps…")
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // vertical divider
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            Layout.topMargin: 10
                            Layout.bottomMargin: 10
                            color: Qt.rgba(1, 1, 1, 0.07)
                        }

                        // ── preview pane ───────────────────────────────────
                        Item {
                            Layout.preferredWidth: 280
                            Layout.fillHeight: true

                            Item {
                                id: previewBody

                                anchors.fill: parent
                                anchors.margins: 20
                                anchors.topMargin: 18
                                visible: root.cur !== null
                                opacity: root.cur !== null ? 1 : 0

                                SequentialAnimation {
                                    id: previewAnim
                                    NumberAnimation { target: previewBody; property: "opacity"; to: 0.35; duration: 55 }
                                    NumberAnimation {
                                        target: previewBody
                                        property: "opacity"
                                        to: 1
                                        duration: 150
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Connections {
                                    target: root
                                    function onSelectedChanged() { if (root.cur !== null) previewAnim.restart() }
                                    function onModeChanged() { if (root.cur !== null) previewAnim.restart() }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Rectangle {
                                        Layout.preferredWidth: 86
                                        Layout.preferredHeight: 86
                                        Layout.alignment: Qt.AlignHCenter
                                        radius: 24
                                        color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.10)
                                        border.width: 1
                                        border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.26)

                                        Image {
                                            id: bigIcon

                                            anchors.centerIn: parent
                                            width: 52
                                            height: 52
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            source: {
                                                if (!root.cur) return ""
                                                const n = root.mode === "windows"
                                                    ? root.appClass(root.cur).toLowerCase()
                                                    : (root.cur.icon || "")
                                                return n !== "" ? Quickshell.iconPath(n) : ""
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: bigIcon.status !== Image.Ready
                                            text: root.mode === "windows" ? "󰖯" : "󰀻"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 34
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 16
                                        horizontalAlignment: Text.AlignHCenter
                                        text: !root.cur ? "" : (root.mode === "windows"
                                            ? root.cur.title : root.cur.name)
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 15
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 5
                                        horizontalAlignment: Text.AlignHCenter
                                        visible: text !== ""
                                        text: !root.cur ? "" : (root.mode === "windows"
                                            ? root.appClass(root.cur)
                                            : (root.cur.genericName || root.cur.comment || ""))
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 16
                                        implicitHeight: 1
                                        color: Qt.rgba(1, 1, 1, 0.07)
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 14
                                        spacing: 12

                                        Repeater {
                                            model: root.metaRows

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 3

                                                Text {
                                                    text: modelData.label
                                                    color: Theme.dim
                                                    font.family: Theme.font
                                                    font.pixelSize: 8
                                                    font.letterSpacing: 1.2
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.value
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                    wrapMode: Text.Wrap
                                                    maximumLineCount: 2
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 38
                                        radius: 11
                                        color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.12)
                                        border.width: 1
                                        border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.26)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 6

                                            Text {
                                                text: "↵"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: root.mode === "windows" ? "Focus window" : "Launch"
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            Text {
                                                text: (root.cur && root.mode === "apps" &&
                                                       (root.usage[root.cur.id || root.cur.name] || 0) > 0)
                                                    ? (root.usage[root.cur.id || root.cur.name] + "×") : ""
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }

                            // placeholder when nothing is selected
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 8
                                visible: root.cur === null

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "󰍉"
                                    color: Qt.rgba(1, 1, 1, 0.08)
                                    font.family: Theme.font
                                    font.pixelSize: 44
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "type to search"
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }

                    // ── footer ─────────────────────────────────────────────
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        color: Qt.rgba(1, 1, 1, 0.018)

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.07)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            spacing: 6

                            Keycap { label: "↑" }
                            Keycap { label: "↓" }
                            Text {
                                text: "select"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 10
                                Layout.rightMargin: 8
                            }
                            Keycap { label: "tab" }
                            Text {
                                text: root.mode === "apps" ? "windows" : "apps"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 10
                                Layout.rightMargin: 8
                            }
                            Keycap { label: "↵" }
                            Text {
                                text: "open"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 10
                                Layout.rightMargin: 8
                            }
                            Keycap { label: "esc" }
                            Text {
                                text: "close"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 10
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: root.entries.length + (root.mode === "windows"
                                    ? (root.entries.length === 1 ? " window" : " windows")
                                    : (root.entries.length === 1 ? " app" : " apps"))
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }
    }
}
