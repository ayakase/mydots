// Notifications.qml — notification daemon + popup stack in Quickshell.
// Notification daemon: owns org.freedesktop.Notifications, draws the cards.
// Each card owns its enter/exit lifecycle (NotificationCard + SurfaceState);
// rows stay in the model until their collapse animation reports finished, so
// dismissing never pulls the deck out from under the remaining cards.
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

    property int counter: 0

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    ListModel { id: cards }

    function indexOf(uid) {
        for (let i = 0; i < cards.count; ++i)
            if (cards.get(i).uid === uid) return i
        return -1
    }

    function activeCount() {
        let n = 0
        for (let i = 0; i < cards.count; ++i)
            if (!cards.get(i).closing) n++
        return n
    }

    // start the exit animation; the card removes its row when it finishes
    function dismiss(uid) {
        const i = root.indexOf(uid)
        if (i < 0) return
        if (!cards.get(i).closing) cards.setProperty(i, "closing", true)
    }

    function remove(uid) {
        const i = root.indexOf(uid)
        if (i >= 0) cards.remove(i)
    }

    function dismissAll() {
        for (let i = 0; i < cards.count; ++i)
            if (!cards.get(i).closing) cards.setProperty(i, "closing", true)
    }

    function push(n) {
        // keep at most 5 live cards; the oldest fades out rather than snapping
        let live = []
        for (let i = 0; i < cards.count; ++i)
            if (!cards.get(i).closing) live.push(cards.get(i).uid)
        while (live.length >= 5) root.dismiss(live.shift())

        cards.append({
            uid: root.counter++,
            summary: n.summary || "",
            body: n.body || "",
            appName: n.appName || "",
            appIcon: n.appIcon || "",
            critical: n.urgency === 2,
            timeout: n.expireTimeout > 0 ? n.expireTimeout : 6000,
            closing: false
        })

        // giữ trong lịch sử của server (hiện chưa mở UI lịch sử)
        n.tracked = true
    }

    IpcHandler {
        target: "notifications"
        function count(): string { return String(root.activeCount()) }
        function clear() { root.dismissAll() }
        function state(): string {
            return JSON.stringify({
                active: root.activeCount(),
                total: cards.count,
                dismissing: cards.count - root.activeCount()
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

    PanelWindow {
        id: win

        visible: cards.count > 0
        screen: root.targetScreen
        anchors {
            top: true
            right: true
        }
        margins.top: ShellLayout.barInset + 8
        margins.right: 8
        implicitWidth: 380
        implicitHeight: column.childrenRect.height
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Column {
            id: column

            width: parent.width
            spacing: 0

            Repeater {
                model: cards

                delegate: NotificationCard {
                    width: column.width
                    uid: model.uid
                    summary: model.summary
                    body: model.body
                    appName: model.appName
                    appIcon: model.appIcon
                    critical: model.critical
                    timeout: model.timeout
                    closing: model.closing

                    onDismissRequested: (id) => root.dismiss(id)
                    onFinished: (id) => root.remove(id)
                }
            }
        }
    }
}
