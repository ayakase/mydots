// MailState.qml — shared state + daemon/action plumbing for the mail widget.
// Owns the background maild.py process, polls scripts/mail.py summary and
// exposes counts/items to both the top-bar pill and the dropdown panel.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/mail.py")
        .toString().replace("file://", "")
    readonly property string daemonPath: Qt.resolvedUrl("../scripts/maild.py")
        .toString().replace("file://", "")

    property bool ready: false
    property string errorText: ""
    property int configured: 0
    property int unread: 0
    property int fresh: 0
    property int freshOtp: 0
    property int total: 0
    property var accounts: []
    property var items: []
    property double updatedAt: 0
    property double lastRefreshAt: 0
    property string actingId: ""
    readonly property bool refreshing: summaryProc.running

    function refresh() {
        if (summaryProc.running) return
        summaryProc.running = true
    }

    function refreshSoon() {
        refreshDebounce.restart()
    }

    function applyPayload(payload) {
        if (!payload || payload.ok !== true) {
            root.errorText = payload && payload.error
                ? String(payload.error) : "mail query failed"
            return
        }
        root.errorText = ""
        root.configured = Number(payload.configured) || 0
        root.unread = Number(payload.unread) || 0
        root.fresh = Number(payload.fresh) || 0
        root.freshOtp = Number(payload.fresh_otp) || 0
        root.total = Number(payload.total) || 0
        root.accounts = payload.accounts || []
        root.items = payload.items || []
        root.updatedAt = Number(payload.updated) || 0
        root.ready = true
        root.lastRefreshAt = Date.now()
    }

    function _patchItem(id, changes) {
        const list = root.items || []
        const out = []
        let found = false
        for (let i = 0; i < list.length; ++i) {
            const it = list[i]
            if (it && String(it.id) === String(id)) {
                out.push(Object.assign({}, it, changes))
                found = true
            } else {
                out.push(it)
            }
        }
        if (found) root.items = out
    }

    function _patchAccountsFresh() {
        const list = root.accounts || []
        const out = []
        for (let i = 0; i < list.length; ++i) {
            const a = list[i]
            out.push(a ? Object.assign({}, a, { fresh: 0, fresh_otp: 0 }) : a)
        }
        root.accounts = out
    }

    function markSeen() {
        if (seenProc.running) return
        if (root.fresh > 0) {
            root.fresh = 0
            root.freshOtp = 0
            root._patchAccountsFresh()
            const list = root.items || []
            const out = []
            for (let i = 0; i < list.length; ++i) {
                const it = list[i]
                out.push(it && it.fresh ? Object.assign({}, it, { fresh: false }) : it)
            }
            root.items = out
        }
        seenProc.running = true
    }

    function setRead(id, read) {
        if (markProc.running) return
        root.actingId = String(id)
        // optimistic until the IMAP STORE finishes (~1s)
        let wasUnread = false
        let wasFresh = false
        let wasFreshOtp = false
        const list = root.items || []
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && String(list[i].id) === String(id)) {
                wasUnread = !!list[i].unread
                wasFresh = !!list[i].fresh
                wasFreshOtp = wasFresh && !!list[i].otp
                break
            }
        }
        if (read) {
            root._patchItem(id, { unread: false, fresh: false })
            if (wasUnread && root.unread > 0) root.unread -= 1
            if (wasFresh) {
                root.fresh = Math.max(0, root.fresh - 1)
                if (wasFreshOtp && root.freshOtp > 0) root.freshOtp -= 1
            }
        } else {
            root._patchItem(id, { unread: true })
            if (!wasUnread) root.unread += 1
        }
        markProc.command = ["python3", root.scriptPath, "mark", String(id),
            read ? "seen" : "unread"]
        markProc.running = true
    }

    function markRead(id) {
        root.setRead(id, true)
    }

    function markUnread(id) {
        root.setRead(id, false)
    }

    function openItem(id) {
        if (openProc.running) return
        openProc.command = ["python3", root.scriptPath, "open", String(id)]
        openProc.running = true
    }

    function copyText(text) {
        if (!text || copyProc.running) return
        copyProc.command = ["wl-copy", String(text)]
        copyProc.running = true
    }

    // ── background daemon ──────────────────────────────────────────────
    property Process daemonProc: Process {

        command: ["sh", "-c", "MYDOTS_MAIL_PARENT_CHECK=1 exec python3 -u '"
            + root.daemonPath.replace(/'/g, "'\\''") + "'"]
        running: true

        onExited: (exitCode, exitStatus) => {
            // 75 = another instance already holds the lock (e.g. after a live
            // QML reload); check back slowly instead of spawn-looping.
            daemonRestart.interval = exitCode === 75 ? 15000 : 3000
            daemonRestart.restart()
        }
    }

    property Timer daemonRestart: Timer {
        interval: 3000
        repeat: false
        onTriggered: {
            if (!daemonProc.running) daemonProc.running = true
        }
    }

    // ── summary polling (IPC "mail event" triggers an immediate refresh) ──
    property Process summaryProc: Process {

        command: ["python3", root.scriptPath, "summary", "--limit", "100"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyPayload(JSON.parse(this.text))
                } catch (e) {
                    root.errorText = "mail query failed"
                }
                root.lastRefreshAt = Date.now()
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    property Timer refreshDebounce: Timer {
        interval: 140
        onTriggered: root.refresh()
    }

    property Process seenProc: Process {

        command: ["python3", root.scriptPath, "seen"]
        onExited: (exitCode, exitStatus) => root.refreshSoon()
    }

    property Process markProc: Process {

        command: []
        onExited: (exitCode, exitStatus) => {
            root.actingId = ""
            root.refreshSoon()
        }
    }

    property Process openProc: Process {

        command: []
    }

    property Process copyProc: Process {

        command: []
    }
}
