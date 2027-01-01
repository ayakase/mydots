// Notifications.qml — notification daemon + right-edge history drawer.
// Notification popups are hidden; incoming notifications are stored in
// mydots.db via scripts/notifications.py. A small rounded handle at the
// vertical centre of the right edge opens the full-height history drawer on
// hover; the drawer stays open while the pointer is inside it and closes when
// the pointer leaves. Also opens from the bar bell or Super+N.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "."

Scope {
    id: notif

    readonly property string historyScript: Qt.resolvedUrl("../scripts/notifications.py")
        .toString().replace("file://", "")

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    property var drawerScreen: null
    property double lastCloseAt: 0
    property bool panelHovered: false
    property bool hasPanelPointer: false
    property bool mouseTriggered: false

    readonly property int drawerEdge: 16
    readonly property int drawerPanelW: 430
    readonly property int handleW: 17
    readonly property int handleH: 30
    readonly property real handleMaxScale: 1.5

    property real cursorProximity: 0
    readonly property string cursorScript: Qt.resolvedUrl("../scripts/cursor-proximity.py")
        .toString().replace("file://", "")

    readonly property real handleOpacity: {
        if (cursorProximity <= 0) return 0
        let t = Math.min(1, cursorProximity / 0.28)
        return t * t * (3 - 2 * t)
    }

    readonly property real handleScale: {
        let t = Math.max(0, Math.min(1, (cursorProximity - 0.10) / 0.90))
        t = t * t * (3 - 2 * t)
        return 0.85 + (handleMaxScale - 0.85) * t
    }

    Process {
        id: cursorProc
        command: ["python3", "-u", notif.cursorScript]
        running: true
        stdout: SplitParser {
            onRead: (line) => {
                const v = parseFloat(line)
                if (isFinite(v))
                    notif.cursorProximity = Math.max(0, Math.min(1, v))
            }
        }
        onExited: cursorRestart.restart()
    }

    Timer {
        id: cursorRestart
        interval: 800
        onTriggered: {
            if (!cursorProc.running) cursorProc.running = true
        }
    }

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
        openDuration: Motion.spatial
        closeDuration: Motion.spatial
        openEasing: Motion.spatialSpline
        closeEasing: Motion.spatialSpline
        openCurve: Motion.spatialCurve
        closeCurve: Motion.spatialCurve
        onClosed: notif.drawerClosed()
    }

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function showHistory(screen, fromMouse, instant) {
        if (screen) notif.drawerScreen = screen
        else if (!notif.drawerScreen) notif.drawerScreen = notif.targetScreen
        if (Panels.active !== "") Panels.close()
        notif.refresh()
        notif.panelHovered = false
        notif.hasPanelPointer = false
        notif.mouseTriggered = !!fromMouse
        if (!life.open) {
            if (instant === true) life.showNow()
            else life.show()
        }
    }

    function hideHistory() {
        notif.lastCloseAt = Date.now()
        if (life.open || life.shown) life.hide()
    }

    function hideHistoryNow() {
        notif.lastCloseAt = Date.now()
        if (life.open || life.shown) {
            life.reset()
            notif.drawerClosed()
        }
    }

    function toggleHistory(screen, fromMouse) {
        if (life.open) notif.hideHistory()
        else notif.showHistory(screen, !!fromMouse)
    }

    function openFromHandle(screen) {
        if (life.open || life.shown || Date.now() - notif.lastCloseAt < 500) return
        notif.showHistory(screen, true)
    }

    function onPointerPosition(x, y, w, h) {
        if (!notif.mouseTriggered || !life.open) return
        // Treat the right-edge strip between the panel and the screen edge as
        // part of the panel so moving in from the handle never crosses a gap.
        const inPanel = x >= w - notif.drawerPanelW - notif.drawerEdge
            && x <= w
            && y >= ShellLayout.windowTop
            && y <= h - notif.drawerEdge
        if (inPanel) {
            notif.hasPanelPointer = true
            notif.panelHovered = true
        } else {
            notif.panelHovered = false
            notif.hideHistory()
        }
    }

    function drawerClosed() {
        notif.panelHovered = false
        notif.hasPanelPointer = false
        notif.mouseTriggered = false
        notif.armedClear = false
        notif.copiedId = ""
    }

    function runAction(args) {
        const q = notif.actionQueue.slice()
        q.push(args)
        notif.actionQueue = q
        notif.pumpActions()
    }

    function pumpActions() {
        if (actionProc.running || notif.actionQueue.length === 0) return
        const next = notif.actionQueue[0]
        notif.actionQueue = notif.actionQueue.slice(1)
        actionProc.command = ["python3", notif.historyScript].concat(next)
        actionProc.running = true
    }

    function seen() {
        if (notif.unread > 0) notif.runAction(["seen"])
    }

    function remove(id) {
        notif.runAction(["delete", String(id)])
    }

    function clearHistory() {
        notif.runAction(["clear"])
    }

    function pressClear() {
        if (!notif.armedClear) {
            notif.armedClear = true
            clearArmTimer.restart()
            return
        }
        notif.armedClear = false
        notif.clearHistory()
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
        notif.copiedId = String(item.id)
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
        const q = notif.pendingHistory.slice()
        q.push(item)
        notif.pendingHistory = q
        notif.drainHistory()
    }

    function drainHistory() {
        if (historyProc.running || notif.pendingHistory.length === 0) return
        const next = notif.pendingHistory[0]
        notif.pendingHistory = notif.pendingHistory.slice(1)
        historyProc.command = ["python3", notif.historyScript, "add", JSON.stringify(next)]
        historyProc.running = true
    }

    Process {
        id: historyProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: notif.drainHistory()
        }
        onRunningChanged: if (!running) notif.drainHistory()
    }

    function push(n) {
        n.tracked = true
        notif.persistNotification(n)
        if (life.open) refreshSoon.restart()
    }

    Process { id: copyProc; command: [] }

    Timer {
        id: copiedTimer
        interval: 1400
        onTriggered: notif.copiedId = ""
    }

    Timer {
        id: clearArmTimer
        interval: 3500
        onTriggered: notif.armedClear = false
    }

    Timer {
        id: refreshSoon
        interval: 120
        onTriggered: notif.refresh()
    }

    Process {
        id: listProc
        command: ["python3", notif.historyScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    if (data.ok) {
                        notif.items = data.items || []
                        notif.total = Number(data.total) || 0
                        notif.unread = Number(data.unread) || 0
                        notif.ready = true
                        if (life.open && notif.unread > 0 && !actionProc.running)
                            notif.seen()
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
            notif.pumpActions()
            refreshSoon.restart()
        }
    }

    IpcHandler {
        target: "notifications"
        function count(): string { return "0" }
        function clear() { notif.clearHistory() }
        function history() { notif.toggleHistory(undefined, false) }
        function bell() { notif.toggleHistory(undefined, true) }
        function open() { notif.showHistory(undefined, false) }
        function close() { notif.hideHistory() }
        function state(): string {
            return JSON.stringify({
                active: 0,
                total: notif.total,
                unread: notif.unread,
                dismissing: 0,
                historyOpen: life.open,
                historyShown: life.shown,
                historyState: life.state,
                historyProgress: Number(life.progress.toFixed(4)),
                panelHovered: notif.panelHovered,
                mouseTriggered: notif.mouseTriggered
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

        onNotification: (n) => notif.push(n)
    }

    // ── right-edge handle (one per screen) ─────────────────────────────
    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: handleWin

            required property var modelData
            screen: modelData

            readonly property real handleW: notif.handleW
            readonly property real handleH: notif.handleH
            readonly property real maxW: Math.ceil(notif.handleW * notif.handleMaxScale)
            readonly property real maxH: Math.ceil(notif.handleH * notif.handleMaxScale)
            readonly property real centerY: height / 2
            readonly property real handleY: Math.max(70,
                Math.round(centerY - handleH / 2))

            visible: false // left rail now owns notifications entry
            anchors {
                top: true
                bottom: true
                right: true
            }
            implicitWidth: maxW
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-notifications-handle"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {
                x: 0
                y: Math.round(handleWin.centerY - handleWin.maxH / 2)
                width: handleWin.maxW
                height: handleWin.maxH
            }

            Item {
                id: handle

                x: handleWin.maxW - handleWin.handleW
                y: handleWin.handleY
                width: handleWin.handleW
                height: handleWin.handleH
                opacity: notif.handleOpacity
                scale: notif.handleScale
                transformOrigin: Item.Right

                Behavior on scale {
                    NumberAnimation {
                        duration: Motion.dur(110)
                        easing.type: Motion.enter
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.dur(110)
                        easing.type: Motion.enter
                    }
                }

                // Full squashed circle centred on the screen edge; only its
                // left half is inside the surface.
                readonly property real cx: width
                readonly property real cy: height / 2
                readonly property real rx: width - 2
                readonly property real ry: height / 2 - 1
                readonly property real k: 0.55228475

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeWidth: 1
                        strokeColor: Theme.alpha(Theme.accent,
                            handleMouse.containsMouse ? 0.55 : 0.24)
                        fillColor: Theme.alpha(Theme.accent,
                            handleMouse.containsMouse ? 0.16 : 0.05)

                        startX: handle.cx
                        startY: handle.cy - handle.ry
                        PathCubic {
                            x: handle.cx + handle.rx
                            y: handle.cy
                            control1X: handle.cx + handle.rx * handle.k
                            control1Y: handle.cy - handle.ry
                            control2X: handle.cx + handle.rx
                            control2Y: handle.cy - handle.ry * handle.k
                        }
                        PathCubic {
                            x: handle.cx
                            y: handle.cy + handle.ry
                            control1X: handle.cx + handle.rx
                            control1Y: handle.cy + handle.ry * handle.k
                            control2X: handle.cx + handle.rx * handle.k
                            control2Y: handle.cy + handle.ry
                        }
                        PathCubic {
                            x: handle.cx - handle.rx
                            y: handle.cy
                            control1X: handle.cx - handle.rx * handle.k
                            control1Y: handle.cy + handle.ry
                            control2X: handle.cx - handle.rx
                            control2Y: handle.cy + handle.ry * handle.k
                        }
                        PathCubic {
                            x: handle.cx
                            y: handle.cy - handle.ry
                            control1X: handle.cx - handle.rx
                            control1Y: handle.cy - handle.ry * handle.k
                            control2X: handle.cx - handle.rx * handle.k
                            control2Y: handle.cy - handle.ry
                        }
                    }
                }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeWidth: 1.8
                        strokeColor: handleMouse.containsMouse
                            ? Theme.accent : Theme.alpha(Theme.fg, 0.72)
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin

                        startX: handle.width * 0.66
                        startY: handle.height * 0.35
                        PathLine {
                            x: handle.width * 0.43
                            y: handle.height * 0.50
                        }
                        PathLine {
                            x: handle.width * 0.66
                            y: handle.height * 0.65
                        }
                    }
                }

                MouseArea {
                    id: handleMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        if (!notif.drawerOpen)
                            notif.openFromHandle(handleWin.modelData)
                    }
                    onClicked: notif.showHistory(handleWin.modelData, true)
                }
            }

        }
    }

    // ── right-edge full-height history drawer ──────────────────────────
    PanelWindow {
        id: drawerWin

        screen: notif.drawerScreen || notif.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            x: ShellLayout.railContentX - 2
            y: 0
            width: life.shown ? drawerWin.width - x : 0
            height: life.shown ? drawerWin.height : 0
        }

        Shortcut { enabled: life.open; sequence: "Escape"; onActivated: notif.hideHistory() }

        Rectangle {
            x: ShellLayout.railContentX
            y: 0
            width: parent.width - x
            height: parent.height
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0
        }

        MouseArea {
            x: ShellLayout.railContentX
            y: 0
            width: parent.width - x
            height: parent.height
            onClicked: if (life.open) notif.hideHistory()
        }

        LeftPanelBackdrop {
            id: backdrop
            active: life.shown
            target: panel
        }

        Rectangle {
            id: panel

            width: ShellLayout.railPanelWidth


            height: Math.round((parent.height - ShellLayout.barInset - ShellLayout.railBorder) * 2 / 3)


            // Anchor the panel top beside the hovered rail icon (Caelestia
            // style currentCenter tracking), clamped to the screen.
            y: Math.max(ShellLayout.barInset,
                Math.min(parent.height - ShellLayout.railBorder - height,
                    ShellLayout.railAnchorY - 28))
            x: ShellLayout.railContentX - (width + 16) * (1 - life.progress)
            radius: ShellLayout.panelRadius
            clip: true
            color: "transparent"

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: life.shown
                asynchronous: false
                opacity: life.open ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.dur(Motion.normal)
                        easing.type: Motion.enter
                    }
                }
                sourceComponent: Component {
                    Item {
                        id: contentPivot
                x: panel.width / 2
                y: panel.height / 2
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(
                        backdrop.physM00, backdrop.physM01, 0, 0,
                        backdrop.physM01, backdrop.physM11, 0, 0,
                        0, 0, 1, 0,
                        0, 0, 0, 1)
                }

                Item {
                    id: contentStage
                    x: -panel.width / 2
                    y: -panel.height / 2
                    width: panel.width
                    height: panel.height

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
                        visible: notif.ready
                        width: countLabel.implicitWidth + 14
                        height: 20
                        radius: 8
                        color: Theme.alpha(Theme.accent, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.30)

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: notif.items.length
                                + (notif.items.length === 1 ? " item" : " items")
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    Rectangle {
                        visible: notif.total > 0
                        width: clearLabel.implicitWidth + 20
                        height: 22
                        radius: 8
                        color: notif.armedClear
                            ? Theme.alpha(Theme.red, 0.22)
                            : (clearHover.hovered ? Theme.chip : Theme.alpha(Theme.fg, 0.05))
                        border.width: 1
                        border.color: notif.armedClear
                            ? Theme.alpha(Theme.red, 0.6) : Theme.line

                        HoverHandler {
                            id: clearHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: notif.armedClear ? "sure?" : "clear"
                            color: notif.armedClear ? Theme.red : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: notif.armedClear
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notif.pressClear()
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
                        model: notif.items
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: rowItem

                            required property var modelData

                            readonly property string key: String(modelData.id)
                            readonly property bool isCopied: notif.copiedId === key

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
                                onClicked: notif.copyRow(rowItem.modelData)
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
                                            : notif.timeText(rowItem.modelData.ts)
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
                                                notif.remove(rowItem.modelData.id)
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
                        visible: notif.items.length === 0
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
                            text: notif.ready ? "no notifications yet" : "loading…"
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
                }
        }

        Item {
            id: pointerTracker

            anchors.fill: parent
            z: 1000

            HoverHandler {
                id: windowHover

                onPointChanged: {
                    notif.onPointerPosition(point.position.x, point.position.y,
                        pointerTracker.width, pointerTracker.height)
                }
                onHoveredChanged: {
                    if (!hovered && notif.mouseTriggered && notif.hasPanelPointer)
                        notif.hideHistory()
                }
            }
        }
    }
}
