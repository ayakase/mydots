// Launcher.qml — radial HUD launcher: a rotating dial of apps around a
// central readout, framed like a targeting interface.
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
    property bool hoverReady: false

    readonly property int count: root.entries.length
    readonly property real ringR: Math.min(350, Math.max(200, root.count * 52 / (2 * Math.PI)))
    readonly property real ringAngle: -(root.selected * 360 / Math.max(1, root.count))

    readonly property var cur: (root.selected >= 0 && root.selected < root.count)
        ? root.entries[root.selected] : null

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
        root.hoverReady = false
        input.text = ""
        root.refresh()
        input.forceActiveFocus()
        focusTimer.restart()
        hoverTimer.restart()
    }

    function dismiss() {
        root.open = false
        root.closing = true
        closeTimer.restart()
        root.query = ""
        input.text = ""
    }

    function moveSel(delta) {
        if (root.count === 0) return
        root.selected = Math.max(0, Math.min(root.count - 1, root.selected + delta))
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
                                    count: root.count })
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
        interval: 150
        onTriggered: root.closing = false
    }

    Timer {
        id: hoverTimer
        interval: 240
        onTriggered: root.hoverReady = true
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
        running: root.open && root.mode === "apps" && root.count === 0 && root.query === ""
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

        // invisible click-away catcher
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        // dark takeover with dot grid + vignette: the HUD is its own space
        Canvas {
            id: backdrop

            anchors.fill: parent
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.open ? 160 : 120 } }

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d")
                const w = width
                const h = height
                ctx.clearRect(0, 0, w, h)

                ctx.fillStyle = "rgba(9,9,15,0.95)"
                ctx.fillRect(0, 0, w, h)

                // dot matrix
                ctx.fillStyle = "rgba(255,255,255,0.045)"
                for (let x = 24; x < w; x += 48)
                    for (let y = 24; y < h; y += 48)
                        ctx.fillRect(x, y, 1.5, 1.5)

                // side rulers
                ctx.strokeStyle = "rgba(198,160,246,0.18)"
                ctx.lineWidth = 1
                const top = h * 0.18
                const bot = h * 0.82
                let idx = 0
                for (let y = top; y < bot; y += 14) {
                    const len = idx % 5 === 0 ? 14 : 7
                    ctx.beginPath(); ctx.moveTo(30, y); ctx.lineTo(30 + len, y); ctx.stroke()
                    ctx.beginPath(); ctx.moveTo(w - 30, y); ctx.lineTo(w - 30 - len, y); ctx.stroke()
                    idx++
                }

                // vignette
                const g = ctx.createRadialGradient(w / 2, h * 0.44, Math.min(w, h) * 0.22,
                                                   w / 2, h * 0.44, Math.max(w, h) * 0.72)
                g.addColorStop(0, "rgba(0,0,0,0)")
                g.addColorStop(1, "rgba(0,0,0,0.55)")
                ctx.fillStyle = g
                ctx.fillRect(0, 0, w, h)
            }
        }

        Item {
            id: hud

            anchors.fill: parent
            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.97

            Behavior on opacity {
                NumberAnimation { duration: root.open ? 180 : 120; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.open ? 240 : 120; easing.type: Easing.OutCubic }
            }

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

            // ── HUD frame corners ─────────────────────────────────────────
            Item {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: 26
                anchors.topMargin: 26
                width: 30
                height: 30
                Rectangle { width: 30; height: 2; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
                Rectangle { width: 2; height: 30; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
            }
            Item {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 26
                anchors.topMargin: 26
                width: 30
                height: 30
                Rectangle { anchors.right: parent.right; width: 30; height: 2; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
                Rectangle { anchors.right: parent.right; width: 2; height: 30; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
            }
            Item {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 26
                anchors.bottomMargin: 26
                width: 30
                height: 30
                Rectangle { anchors.bottom: parent.bottom; width: 30; height: 2; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
                Rectangle { anchors.bottom: parent.bottom; width: 2; height: 30; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
            }
            Item {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 26
                anchors.bottomMargin: 26
                width: 30
                height: 30
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 30; height: 2; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 30; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
            }

            // top-left label
            Text {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: 68
                anchors.topMargin: 32
                text: "MYDOTS // LAUNCHER"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 9
                font.letterSpacing: 2.4
            }

            // top-right mode tabs
            Row {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 68
                anchors.topMargin: 28
                spacing: 18

                Item {
                    width: appsTab.implicitWidth
                    height: 22

                    Text {
                        id: appsTab
                        anchors.verticalCenter: parent.verticalCenter
                        text: "APPS"
                        color: root.mode === "apps" ? Theme.accent : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.letterSpacing: 1.8
                        font.bold: root.mode === "apps"
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.accent
                        opacity: root.mode === "apps" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setMode("apps")
                    }
                }

                Item {
                    width: winTab.implicitWidth
                    height: 22

                    Text {
                        id: winTab
                        anchors.verticalCenter: parent.verticalCenter
                        text: "WINDOWS"
                        color: root.mode === "windows" ? Theme.accent : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.letterSpacing: 1.8
                        font.bold: root.mode === "windows"
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.accent
                        opacity: root.mode === "windows" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setMode("windows")
                    }
                }
            }

            // bottom-left hints
            RowLayout {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 68
                anchors.bottomMargin: 29
                spacing: 6

                Keycap { label: "← →" }
                Text {
                    text: "rotate"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 9
                    font.letterSpacing: 0.6
                    Layout.rightMargin: 8
                }
                Keycap { label: "tab" }
                Text {
                    text: root.mode === "apps" ? "windows" : "apps"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 9
                    font.letterSpacing: 0.6
                    Layout.rightMargin: 8
                }
                Keycap { label: "↵" }
                Text {
                    text: root.mode === "windows" ? "focus" : "launch"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 9
                    font.letterSpacing: 0.6
                    Layout.rightMargin: 8
                }
                Keycap { label: "esc" }
                Text {
                    text: "close"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 9
                    font.letterSpacing: 0.6
                }
            }

            // bottom-right readout
            Text {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 68
                anchors.bottomMargin: 30
                text: String(root.count).padStart(2, "0") +
                      (root.mode === "windows"
                          ? (root.count === 1 ? " WINDOW" : " WINDOWS")
                          : (root.count === 1 ? " APP" : " APPS"))
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 9
                font.letterSpacing: 2.2
            }

            // ── dial stage ────────────────────────────────────────────────
            Item {
                id: stage

                width: 900
                height: 900
                anchors.horizontalCenter: parent.horizontalCenter
                y: 34
                scale: Math.min(1, (parent.height - 190) / 900)

                // static reticle: halos, crosshair dashes, cardinal ticks
                Canvas {
                    id: decorStatic

                    anchors.fill: parent
                    property real ringR: root.ringR
                    onRingRChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        const cx = width / 2
                        const cy = height / 2
                        const r = ringR

                        // outer halo circles
                        ctx.lineWidth = 1
                        ctx.strokeStyle = "rgba(198,160,246,0.10)"
                        ctx.beginPath(); ctx.arc(cx, cy, r + 74, 0, Math.PI * 2); ctx.stroke()
                        ctx.beginPath(); ctx.arc(cx, cy, r + 79, 0, Math.PI * 2); ctx.stroke()

                        // inner ring
                        ctx.strokeStyle = "rgba(255,255,255,0.06)"
                        ctx.beginPath(); ctx.arc(cx, cy, Math.max(118, r - 62), 0, Math.PI * 2); ctx.stroke()

                        // dashed crosshair
                        ctx.strokeStyle = "rgba(255,255,255,0.055)"
                        ctx.setLineDash([4, 9])
                        for (let i = 0; i < 4; i++) {
                            const a = i * Math.PI / 2
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(a) * 112, cy + Math.sin(a) * 112)
                            ctx.lineTo(cx + Math.cos(a) * (r + 92), cy + Math.sin(a) * (r + 92))
                            ctx.stroke()
                        }
                        ctx.setLineDash([])

                        // cardinal ticks
                        ctx.strokeStyle = "rgba(198,160,246,0.5)"
                        ctx.lineWidth = 2
                        for (let i = 0; i < 4; i++) {
                            const a = i * Math.PI / 2
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(a) * (r + 64), cy + Math.sin(a) * (r + 64))
                            ctx.lineTo(cx + Math.cos(a) * (r + 88), cy + Math.sin(a) * (r + 88))
                            ctx.stroke()
                        }
                    }
                }

                // radar hand
                Rectangle {
                    id: sweep
                    width: 2
                    height: root.ringR + 46
                    x: parent.width / 2 - 1
                    y: parent.height / 2 - height
                    transformOrigin: Item.Bottom
                    opacity: 0.7
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
                    }

                    RotationAnimator {
                        target: sweep
                        from: 0
                        to: 360
                        duration: 9000
                        loops: Animation.Infinite
                        running: true
                    }
                }

                // slow counter-rotating inner arcs
                Canvas {
                    id: decorSpin2

                    anchors.fill: parent
                    property real ringR: root.ringR
                    onRingRChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        const cx = width / 2
                        const cy = height / 2
                        const r = Math.max(122, ringR - 56)
                        ctx.lineWidth = 1.5
                        ctx.strokeStyle = "rgba(139,213,202,0.20)"
                        for (let i = 0; i < 3; i++) {
                            const s = i * Math.PI * 2 / 3 + 0.35
                            ctx.beginPath(); ctx.arc(cx, cy, r, s, s + 1.15); ctx.stroke()
                        }
                    }

                    RotationAnimator {
                        target: decorSpin2
                        from: 0
                        to: -360
                        duration: 70000
                        loops: Animation.Infinite
                        running: true
                    }
                }

                // fast segmented ring with ticks
                Canvas {
                    id: decorSpin1

                    anchors.fill: parent
                    property real ringR: root.ringR
                    onRingRChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        const cx = width / 2
                        const cy = height / 2
                        const r = ringR + 52

                        ctx.lineWidth = 2
                        ctx.strokeStyle = "rgba(198,160,246,0.30)"
                        for (let i = 0; i < 6; i++) {
                            const s = i * Math.PI / 3 + 0.12
                            ctx.beginPath(); ctx.arc(cx, cy, r, s, s + 0.62); ctx.stroke()
                        }

                        ctx.strokeStyle = "rgba(255,255,255,0.16)"
                        ctx.lineWidth = 1
                        for (let i = 0; i < 60; i++) {
                            const a = i * Math.PI / 30
                            const long = i % 5 === 0
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(a) * (r - 6), cy + Math.sin(a) * (r - 6))
                            ctx.lineTo(cx + Math.cos(a) * (r - (long ? 17 : 11)), cy + Math.sin(a) * (r - (long ? 17 : 11)))
                            ctx.stroke()
                        }
                    }

                    RotationAnimator {
                        target: decorSpin1
                        from: 0
                        to: 360
                        duration: 60000
                        loops: Animation.Infinite
                        running: true
                    }
                }

                // ── central readout ───────────────────────────────────────
                Item {
                    anchors.centerIn: parent
                    width: 340
                    height: 88
                    visible: root.count > 0

                    // pulsing halo around the central tile
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -12
                        width: 112
                        height: 112
                        radius: 36
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.30)

                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.25; to: 0.85; duration: 1100; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.85; to: 0.25; duration: 1100; easing.type: Easing.InOutSine }
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 88
                        height: 88
                        radius: 26
                        color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.12)
                        border.width: 1
                        border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.45)

                        Image {
                            id: centerIcon

                            anchors.centerIn: parent
                            width: 50
                            height: 50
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
                            font.pixelSize: 34
                        }
                    }

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 106
                        width: 360
                        spacing: 5

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: !root.cur ? "" : (root.mode === "windows"
                                ? (root.cur.title || "") : (root.cur.name || ""))
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 19
                            font.bold: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: text !== ""
                            text: !root.cur ? "" : (root.mode === "windows"
                                ? (root.appClass(root.cur) || "")
                                : (root.cur.genericName || root.cur.comment || ""))
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: text !== ""
                            text: !root.cur ? "" : (root.mode === "windows"
                                ? "workspace " + (root.cur.workspace
                                    ? (root.cur.workspace.name || root.cur.workspace.id) : "—")
                                : (root.cur.execString || (root.cur.command || []).join(" ") || ""))
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: root.cur !== null
                            width: launchRow.implicitWidth + 22
                            height: 26
                            radius: 9
                            color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.14)
                            border.width: 1
                            border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.32)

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
                                    text: root.mode === "windows" ? "focus window" : "launch"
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

                // empty state
                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    visible: root.count === 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰍉"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 40
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.query !== ""
                            ? "no signal for \u201c" + root.query + "\u201d"
                            : (root.mode === "windows" ? "no open windows" : "loading apps…")
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                }

                // ── orbiting dial ─────────────────────────────────────────
                Item {
                    id: ring

                    anchors.fill: parent
                    rotation: root.ringAngle

                    Behavior on rotation {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }

                    Repeater {
                        model: root.entries

                        delegate: Item {
                            id: node

                            required property int index
                            required property var modelData

                            readonly property bool sel: node.index === root.selected
                            readonly property real ang: (-90 + node.index * 360 / Math.max(1, root.count)) * Math.PI / 180

                            width: 64
                            height: 64
                            x: ring.width / 2 + Math.cos(node.ang) * root.ringR - width / 2
                            y: ring.height / 2 + Math.sin(node.ang) * root.ringR - height / 2
                            rotation: -root.ringAngle
                            z: node.sel ? 20 : 1
                            scale: node.sel ? 1.42 : 1
                            opacity: 0

                            Behavior on rotation {
                                NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                            }
                            Behavior on scale {
                                NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                            }
                            Behavior on opacity {
                                NumberAnimation { duration: 200 }
                            }

                            Component.onCompleted: opacity = 1

                            HoverHandler {
                                id: nodeHover
                                onHoveredChanged: {
                                    if (hovered && root.hoverReady) root.selected = node.index
                                }
                            }

                            // pulsing ring on the selected node
                            Rectangle {
                                visible: node.sel
                                anchors.fill: tile
                                anchors.margins: -6
                                radius: 18
                                color: "transparent"
                                border.width: 1.5
                                border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.6)

                                SequentialAnimation on opacity {
                                    running: node.sel
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0.3; to: 0.95; duration: 900; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: 0.95; to: 0.3; duration: 900; easing.type: Easing.InOutSine }
                                }
                            }

                            Rectangle {
                                id: tile

                                anchors.centerIn: parent
                                width: 40
                                height: 40
                                radius: 12
                                color: node.sel
                                    ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.18)
                                    : (nodeHover.hovered
                                        ? Qt.rgba(1, 1, 1, 0.09)
                                        : Qt.rgba(1, 1, 1, 0.045))
                                border.width: 1
                                border.color: node.sel
                                    ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.65)
                                    : Qt.rgba(1, 1, 1, 0.08)

                                Behavior on color { ColorAnimation { duration: 140 } }

                                Image {
                                    id: nodeIcon

                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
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
                                    font.pixelSize: 15
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activate(node.index)
                            }
                        }
                    }
                }
            }

            // ── search bar ────────────────────────────────────────────────
            Rectangle {
                id: searchBar

                width: 560
                height: 48
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 160
                radius: 15
                color: Qt.rgba(20 / 255, 20 / 255, 28 / 255, 0.92)
                border.width: 1
                border.color: input.activeFocus
                    ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.45)
                    : Qt.rgba(1, 1, 1, 0.10)

                Behavior on border.color { ColorAnimation { duration: 140 } }

                // accent underline
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width * 0.4
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.55) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 12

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
                            root.refresh()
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

                    Keycap { label: "esc" }
                }
            }
        }
    }
}
