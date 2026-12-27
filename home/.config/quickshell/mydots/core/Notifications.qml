// Notifications.qml — notification daemon + right-edge history drawer.
// Notification popups are hidden; incoming notifications are stored in
// mydots.db via scripts/notifications.py. History slides in from the right
// edge when the pointer touches the screen's right edge (or the bar bell is
// clicked), filling the screen height with no preview pane.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "."

Scope {
    id: root

    readonly property string historyScript: Qt.resolvedUrl("../scripts/notifications.py")
        .toString().replace("file://", "")

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    property var drawerScreen: null
    property double lastCloseAt: 0

    // ── history drawer state ───────────────────────────────────────────
    property var items: []
    property int total: 0
    property int unread: 0
    property bool ready: false
    property bool armedClear: false
    property string copiedId: ""
    property var actionQueue: []

    readonly property alias drawerOpen: life.open
    readonly property alias drawerShown: life.shown
    readonly property alias drawerState: life.state
    readonly property alias drawerProgress: life.progress

    SurfaceState {
        id: life
        openDuration: Motion.slide
        closeDuration: Motion.card
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: root.drawerClosed()
    }

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function showHistory(screen) {
        if (screen) root.drawerScreen = screen
        else if (!root.drawerScreen) root.drawerScreen = root.targetScreen
        if (Panels.active !== "") Panels.close()
        root.refresh()
        if (!life.open) life.show()
    }

    function hideHistory() {
        root.lastCloseAt = Date.now()
        if (life.open || life.shown) life.hide()
    }

    function toggleHistory(screen) {
        if (life.open) root.hideHistory()
        else root.showHistory(screen)
    }

    function openFromEdge(screen) {
        if (life.open || Date.now() - root.lastCloseAt < 500) return
        root.showHistory(screen)
    }

    function drawerClosed() {
        root.armedClear = false
        root.copiedId = ""
    }

    function runAction(args) {
        const q = root.actionQueue.slice()
        q.push(args)
        root.actionQueue = q
        root.pumpActions()
    }

    function pumpActions() {
        if (actionProc.running || root.actionQueue.length === 0) return
        const next = root.actionQueue[0]
        root.actionQueue = root.actionQueue.slice(1)
        actionProc.command = ["python3", root.historyScript].concat(next)
        actionProc.running = true
    }

    function seen() {
        if (root.unread > 0) root.runAction(["seen"])
    }

    function remove(id) {
        root.runAction(["delete", String(id)])
    }

    function clearHistory() {
        root.runAction(["clear"])
    }

    function pressClear() {
        if (!root.armedClear) {
            root.armedClear = true
            clearArmTimer.restart()
            return
        }
        root.armedClear = false
        root.clearHistory()
    }

    function timeText(ts) {
        const d = new Date(ts * 1000)
        const now = new Date()
        const hm = Qt.formatDateTime(d, "hh:mm")
        if (d.toDateString() === now.toDateString()) return hm
        const y = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return "yesterday " + hm
        return Qt.formatDateTime(d, "dd/MM ") + hm
    }

    function copyRow(item) {
        const text = item.summary !== ""
            ? (item.body !== "" ? item.summary + "\n" + item.body : item.summary)
            : item.body
        if (!text) return
        copyProc.command = ["wl-copy", text]
        copyProc.running = true
        root.copiedId = String(item.id)
        copiedTimer.restart()
    }

    // ── persistent history (scripts/notifications.py → mydots.db) ─────
    property var pendingHistory: []

    function persistNotification(n) {
        const item = {
            ts: Math.floor(Date.now() / 1000),
            app: n.appName || "",
            icon: n.appIcon || "",
            summary: n.summary || "",
            body: n.body || "",
            critical: n.urgency === 2
        }
        const q = root.pendingHistory.slice()
        q.push(item)
        root.pendingHistory = q
        root.drainHistory()
    }

    function drainHistory() {
        if (historyProc.running || root.pendingHistory.length === 0) return
        const next = root.pendingHistory[0]
        root.pendingHistory = root.pendingHistory.slice(1)
        historyProc.command = ["python3", root.historyScript, "add", JSON.stringify(next)]
        historyProc.running = true
    }

    Process {
        id: historyProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: root.drainHistory()
        }
        onRunningChanged: if (!running) root.drainHistory()
    }

    function push(n) {
        n.tracked = true
        root.persistNotification(n)
        if (life.open) refreshSoon.restart()
    }

    Process { id: copyProc; command: [] }

    Timer {
        id: copiedTimer
        interval: 1400
        onTriggered: root.copiedId = ""
    }

    Timer {
        id: clearArmTimer
        interval: 3500
        onTriggered: root.armedClear = false
    }

    Timer {
        id: refreshSoon
        interval: 120
        onTriggered: root.refresh()
    }

    Process {
        id: listProc
        command: ["python3", root.historyScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    if (data.ok) {
                        root.items = data.items || []
                        root.total = Number(data.total) || 0
                        root.unread = Number(data.unread) || 0
                        root.ready = true
                        if (life.open && root.unread > 0 && !actionProc.running)
                            root.seen()
                    }
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: actionProc
        command: []
        onExited: (exitCode, exitStatus) => {
            root.pumpActions()
            refreshSoon.restart()
        }
    }

    IpcHandler {
        target: "notifications"
        function count(): string { return "0" }
        function clear() { root.clearHistory() }
        function history() { root.toggleHistory() }
        function open() { root.showHistory() }
        function close() { root.hideHistory() }
        function state(): string {
            return JSON.stringify({
                active: 0,
                total: root.total,
                unread: root.unread,
                dismissing: 0,
                historyOpen: life.open,
                historyShown: life.shown,
                historyState: life.state,
                historyProgress: Number(life.progress.toFixed(4))
            })
        }
    }

    NotificationServer {
        id: server

        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        actionsSupported: true
        actionIconsSupported: true

        onNotification: (n) => root.push(n)
    }

    // ── right-edge hover triggers (one per screen) ─────────────────────
    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            required property var modelData
            screen: modelData

            anchors {
                top: true
                bottom: true
                right: true
            }
            implicitWidth: 2
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-notifications-edge"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) root.openFromEdge(modelData)
                }
            }
        }
    }

    // ── right-edge full-height history drawer ──────────────────────────
    PanelWindow {
        id: drawerWin

        visible: life.shown
        screen: root.drawerScreen || root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: life.closing ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Escape"; onActivated: root.hideHistory() }

        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (life.open) root.hideHistory()
        }

        Rectangle {
            id: panel

            readonly property int edge: 16
            readonly property int panelW: 430

            width: panelW
            height: parent.height - ShellLayout.windowTop - edge
            y: ShellLayout.windowTop
            x: parent.width - panelW - edge + (panelW + edge + 8) * (1 - life.progress)
            radius: 10
            clip: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.95) }
                GradientStop { position: 0.55; color: Theme.alpha(Theme.bg, 0.92) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.bg, 0.90) }
            }
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.40)
            opacity: Math.min(1, life.progress * 1.6)

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: body

                anchors.fill: parent
                anchors.margins: 20
                spacing: 10

                // ── header ─────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 9

                    Text {
                        text: "󰂚"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }
                    Text {
                        text: "Notifications"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: root.ready
                        width: countLabel.implicitWidth + 14
                        height: 20
                        radius: 8
                        color: Theme.alpha(Theme.accent, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.30)

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: root.items.length
                                + (root.items.length === 1 ? " item" : " items")
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    Rectangle {
                        visible: root.total > 0
                        width: clearLabel.implicitWidth + 20
                        height: 22
                        radius: 8
                        color: root.armedClear
                            ? Theme.alpha(Theme.red, 0.22)
                            : (clearHover.hovered ? Theme.chip : Theme.alpha(Theme.fg, 0.05))
                        border.width: 1
                        border.color: root.armedClear
                            ? Theme.alpha(Theme.red, 0.6) : Theme.line

                        HoverHandler {
                            id: clearHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: root.armedClear ? "sure?" : "clear"
                            color: root.armedClear ? Theme.red : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: root.armedClear
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pressClear()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                // ── history list (fills the drawer) ───────────────────
                Rectangle {
                    id: listPane

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 16
                    color: Theme.alpha(Theme.bg, 0.56)
                    border.width: 1
                    border.color: Theme.alpha(Theme.fg, 0.08)
                    clip: true

                    ListView {
                        id: list

                        anchors.fill: parent
                        anchors.margins: 6
                        clip: true
                        spacing: 4
                        model: root.items
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: rowItem

                            required property var modelData

                            readonly property string key: String(modelData.id)
                            readonly property bool isCopied: root.copiedId === key

                            width: list.width
                            height: content.implicitHeight + 16
                            radius: 10
                            color: rowHover.hovered
                                ? Theme.chip : Theme.alpha(Theme.fg, 0.03)
                            border.width: 1
                            border.color: rowItem.modelData.critical
                                ? Theme.alpha(Theme.red, 0.45) : Theme.line

                            HoverHandler { id: rowHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyRow(rowItem.modelData)
                            }

                            Column {
                                id: content
                                x: 10
                                y: 8
                                width: parent.width - 20
                                spacing: 3

                                RowLayout {
                                    width: parent.width
                                    spacing: 6

                                    Image {
                                        visible: rowItem.modelData.icon !== ""
                                        source: rowItem.modelData.icon !== ""
                                            ? Quickshell.iconPath(rowItem.modelData.icon) : ""
                                        Layout.preferredWidth: 14
                                        Layout.preferredHeight: 14
                                        Layout.alignment: Qt.AlignVCenter
                                        fillMode: Image.PreserveAspectFit
                                    }
                                    Text {
                                        visible: rowItem.modelData.icon === ""
                                        text: "󰂚"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: rowItem.modelData.app !== ""
                                            ? rowItem.modelData.app : "System"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: rowItem.isCopied
                                            ? "copied"
                                            : root.timeText(rowItem.modelData.ts)
                                        color: rowItem.isCopied ? Theme.teal : Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: "󰅖"
                                        color: delHover.hovered ? Theme.red : Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 11

                                        HoverHandler {
                                            id: delHover
                                            cursorShape: Qt.PointingHandCursor
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -5
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                root.remove(rowItem.modelData.id)
                                            }
                                        }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    text: rowItem.modelData.summary
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: true
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    text: rowItem.modelData.body
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: list.contentHeight > list.height
                        x: list.x + list.width - 3
                        width: 3
                        radius: 1.5
                        height: Math.max(18, list.height * list.height / list.contentHeight)
                        y: list.y + (list.height - height) * Math.max(0, Math.min(1,
                            list.contentY / Math.max(1, list.contentHeight - list.height)))
                        color: Theme.alpha(Theme.fg, 0.28)
                    }

                    Column {
                        anchors.centerIn: parent
                        visible: root.items.length === 0
                        spacing: 4

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰂜"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 20
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.ready ? "no notifications yet" : "loading…"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
