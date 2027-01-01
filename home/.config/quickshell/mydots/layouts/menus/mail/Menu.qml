// layouts/menus/mail/Menu.qml — right-side mail drawer (list + preview).
//
// Same surface language as the clipboard drawer: a wide, full-height panel
// sliding in from the right edge over a dim backdrop, with keyboard focus.
// Left side lists recent mail from every Gmail account (search + account
// filter chips); right side previews the selected message's plain-text body,
// with OTP copy, read/unread toggle and open-in-Gmail actions.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../core"

Scope {
    id: root

    readonly property int panelW: 980
    readonly property int edge: 16
    readonly property int listW: 390
    readonly property string script: Qt.resolvedUrl("../../../scripts/mail.py")
        .toString().replace("file://", "")

    property string mode: "mail"
    property bool hosted: true

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()

    property string query: ""
    property string filter: ""
    property string selectedId: ""
    property string copiedId: ""
    property string previewId: ""
    property string previewText: ""
    property string previewKind: "none"   // none | loading | text | error
    property string previewError: ""
    property var bodyCache: ({})

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    readonly property var filtered: {
        const q = root.query.trim().toLowerCase()
        const out = []
        const list = MailState.items || []
        const now = new Date()
        const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
        for (let i = 0; i < list.length; ++i) {
            const it = list[i]
            if (!it) continue
            if (root.filter !== "" && it.account !== root.filter) continue
            if (q !== "") {
                const hay = ((it.sender_name || "") + " " + (it.sender || "") + " "
                    + (it.subject || "") + " " + (it.snippet || "") + " "
                    + (it.otp || "") + " " + (it.label || "")).toLowerCase()
                if (!hay.includes(q)) continue
            }
            const d = new Date(Number(it.received_at) * 1000)
            const dayStart = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
            const diffDays = Math.round((todayStart - dayStart) / 86400000)
            let sectionLabel = Qt.formatDateTime(d, "ddd dd/MM/yyyy")
            if (diffDays <= 0) sectionLabel = "Today"
            else if (diffDays === 1) sectionLabel = "Yesterday"
            out.push(Object.assign({}, it, {
                sectionLabel: sectionLabel
            }))
        }
        return out
    }

    readonly property var currentItem: {
        const list = root.filtered
        if (!list || list.length === 0) return null
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && String(list[i].id) === root.selectedId) return list[i]
        }
        return list[0]
    }

    readonly property int selectedIndex: {
        const list = root.filtered
        if (!list || list.length === 0) return -1
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && String(list[i].id) === root.selectedId) return i
        }
        return 0
    }

    readonly property var problems: {
        const out = []
        const list = MailState.accounts || []
        for (let i = 0; i < list.length; ++i) {
            const a = list[i]
            if (!a) continue
            if (a.status === "auth_error" || a.status === "error" || a.error !== "")
                out.push(a)
        }
        return out
    }

    function accountColor(email) {
        const list = MailState.accounts || []
        const palette = [Theme.teal, Theme.accent, Theme.yellow, Theme.green]
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].email === email)
                return palette[i % palette.length] || Theme.teal
        }
        return Theme.teal
    }

    function accountLabel(email) {
        const list = MailState.accounts || []
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].email === email)
                return list[i].label || email
        }
        return email ? String(email) : ""
    }

    function timeText(ts) {
        const d = new Date(Number(ts) * 1000)
        const now = new Date()
        const hm = Qt.formatDateTime(d, "hh:mm")
        if (d.toDateString() === now.toDateString()) return hm
        const y = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return "Yesterday " + hm
        return Qt.formatDateTime(d, "dd/MM") + " " + hm
    }

    function fullTime(ts) {
        const d = new Date(Number(ts) * 1000)
        return Qt.formatDateTime(d, "ddd, dd MMM yyyy · hh:mm")
    }

    function clockText(ts) {
        return Qt.formatDateTime(new Date(Number(ts) * 1000), "hh:mm")
    }

    function reconcileSelection() {
        const list = root.filtered
        if (!list || list.length === 0) {
            if (root.selectedId !== "") root.selectedId = ""
            return
        }
        let found = false
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && String(list[i].id) === root.selectedId) {
                found = true
                break
            }
        }
        if (!found) root.selectedId = String(list[0].id)
        else if (life.open && root.previewId !== root.selectedId) root.schedulePreview()
    }

    function moveSelection(delta) {
        const list = root.filtered
        if (!list || list.length === 0) return
        let idx = root.selectedIndex
        if (idx < 0) idx = 0
        idx = Math.max(0, Math.min(list.length - 1, idx + delta))
        const it = list[idx]
        if (it) {
            root.selectedId = String(it.id)
            if (contentLoader.item) contentLoader.item.positionItem(idx)
        }
    }

    function selectId(id) {
        root.selectedId = String(id)
    }

    function openSelected() {
        const it = root.currentItem
        if (!it) return
        MailState.openItem(it.id)
        root.dismiss()
    }

    function toggleReadSelected() {
        const it = root.currentItem
        if (!it) return
        if (it.unread) MailState.setRead(it.id, true)
        else MailState.setRead(it.id, false)
    }

    function copyOtp(item) {
        if (!item || !item.otp) return
        MailState.copyText(item.otp)
        root.copiedId = String(item.id)
        copiedTimer.restart()
    }

    function clearPreview() {
        root.previewKind = "none"
        root.previewText = ""
        root.previewError = ""
        root.previewId = ""
    }

    function schedulePreview() {
        previewTimer.restart()
    }

    function loadPreview() {
        const it = root.currentItem
        if (!it) {
            root.clearPreview()
            return
        }
        const id = String(it.id)
        const cache = root.bodyCache
        if (cache[id] !== undefined) {
            root.previewId = id
            root.previewText = cache[id]
            root.previewError = ""
            root.previewKind = "text"
            return
        }
        if (previewProc.running) {
            previewTimer.restart()
            return
        }
        root.previewId = id
        root.previewText = ""
        root.previewError = ""
        root.previewKind = "loading"
        previewProc.targetId = id
        previewProc.command = ["python3", root.script, "message", id]
        previewProc.running = true
    }

    function openWith(m, instant) {
        root.mode = "mail"
        root.query = ""
        root.filter = ""
        root.selectedId = ""
        root.copiedId = ""
        if (contentLoader.item) contentLoader.item.clearSearch()
        root.clearPreview()
        if (instant === true) life.showNow()
        else life.show()
        root.reconcileSelection()
        root.schedulePreview()
        if (contentLoader.item) contentLoader.item.focusSearch()
        Qt.inputMethod.reset()
        if (MailState.fresh > 0) MailState.markSeen()
        else MailState.refresh()
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        life.hide()
    }

    function closeNow() {
        if (!life.open && !life.shown) return
        life.reset()
        if (typeof root.surfaceClosed === "function") root.surfaceClosed()
    }

    function surfaceClosed() {
        root.query = ""
        root.filter = ""
        root.selectedId = ""
        root.copiedId = ""
        if (contentLoader.item) contentLoader.item.clearSearch()
        root.clearPreview()
        root.bodyCache = ({})
        root.surfaceIdle()
    }

    onSelectedIdChanged: {
        if (contentLoader.item) contentLoader.item.resetBodyScroll()
        if (life.open) root.schedulePreview()
    }
    onFilteredChanged: Qt.callLater(root.reconcileSelection)
    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (life.shown) root.openWith(root.mode)
    }

    Timer {
        id: previewTimer
        interval: 70
        onTriggered: root.loadPreview()
    }

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copiedId = ""
    }

    Process {
        id: previewProc

        property string targetId: ""
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                let payload = null
                try {
                    payload = JSON.parse(this.text || "{}")
                } catch (e) {
                    payload = null
                }
                if (!payload || payload.ok !== true) {
                    if (String(root.previewId) === String(previewProc.targetId)) {
                        root.previewKind = "error"
                        root.previewError = payload && payload.error
                            ? String(payload.error) : "could not load preview"
                    }
                    return
                }
                const item = payload.item || {}
                const body = String(item.body || "")
                const cache = Object.assign({}, root.bodyCache)
                cache[previewProc.targetId] = body
                root.bodyCache = cache
                const cur = root.currentItem
                if (cur && String(cur.id) === String(previewProc.targetId)) {
                    root.previewId = previewProc.targetId
                    root.previewText = body
                    root.previewError = ""
                    root.previewKind = "text"
                    if (contentLoader.item) contentLoader.item.resetBodyScroll()
                } else if (life.open) {
                    root.schedulePreview()
                }
            }
        }
    }

    SurfaceState {
        id: life
        openDuration: Motion.spatial
        closeDuration: Motion.spatial
        openEasing: Motion.spatialSpline
        closeEasing: Motion.spatialSpline
        openCurve: Motion.spatialCurve
        closeCurve: Motion.spatialCurve
        onClosed: root.surfaceClosed()
    }

    PanelWindow {
        id: win

        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-mail"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            x: ShellLayout.railContentX - 2
            y: 0
            width: life.shown ? win.width - x : 0
            height: life.shown ? win.height : 0
        }

        // dim backdrop, same as the clipboard drawer
        Rectangle {
            x: ShellLayout.railContentX
            y: 0
            width: parent.width - x
            height: parent.height
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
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
                        function clearSearch() { inp.text = "" }
                        function focusSearch() { inp.forceActiveFocus() }
                        function resetBodyScroll() { if (bodyFlick) bodyFlick.contentY = 0 }
                        function positionItem(i) { listView.positionViewAtIndex(i, ListView.Contain) }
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
                anchors.margins: 22
                spacing: 12

                // ── header ─────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 9

                    Text {
                        text: "󰇮"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 18
                    }
                    Text {
                        text: "Mail"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 16
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    // account filter chips
                    Rectangle {
                        readonly property bool active: root.filter === ""

                        Layout.preferredWidth: allChip.implicitWidth + 20
                        Layout.preferredHeight: 28
                        radius: 9
                        color: active ? Theme.alpha(Theme.accent, 0.22)
                            : (allHover.hovered ? Theme.alpha(Theme.fg, 0.09)
                                : Theme.alpha(Theme.fg, 0.045))
                        border.width: 1
                        border.color: active ? Theme.alpha(Theme.accent, 0.55) : Theme.line

                        Row {
                            id: allChip
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: "All"
                                color: parent.parent.active ? Theme.accent : Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: parent.parent.active
                            }
                            Text {
                                visible: MailState.unread > 0
                                text: String(MailState.unread)
                                color: parent.parent.active ? Theme.accent : Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                        HoverHandler { id: allHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.filter = ""
                        }
                    }

                    Repeater {
                        model: MailState.accounts

                        delegate: Rectangle {
                            id: acctChip

                            required property var modelData
                            readonly property bool active: root.filter === acctChip.modelData.email
                            readonly property color hue: root.accountColor(acctChip.modelData.email)

                            Layout.preferredWidth: acctChipRow.implicitWidth + 20
                            Layout.preferredHeight: 28
                            radius: 9
                            color: active ? Theme.alpha(hue, 0.22)
                                : (acctHover.hovered ? Theme.alpha(Theme.fg, 0.09)
                                    : Theme.alpha(Theme.fg, 0.045))
                            border.width: 1
                            border.color: active ? Theme.alpha(hue, 0.6) : Theme.line

                            Row {
                                id: acctChipRow
                                anchors.centerIn: parent
                                spacing: 4

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 5
                                    height: 5
                                    radius: 3
                                    color: acctChip.hue
                                }
                                Text {
                                    text: acctChip.modelData.label || acctChip.modelData.email
                                    color: acctChip.active ? acctChip.hue : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: acctChip.active
                                }
                                Text {
                                    visible: Number(acctChip.modelData.unread) > 0
                                    text: String(acctChip.modelData.unread || 0)
                                    color: acctChip.active ? acctChip.hue : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                            HoverHandler { id: acctHover; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.filter = root.filter === acctChip.modelData.email
                                        ? "" : acctChip.modelData.email
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: MailState.ready
                        Layout.preferredWidth: countLabel.implicitWidth + 18
                        Layout.preferredHeight: 26
                        radius: 9
                        color: Theme.alpha(Theme.teal, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.teal, 0.30)

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: root.filtered.length
                                + (root.filtered.length === (MailState.items || []).length
                                    ? " mails"
                                    : " / " + (MailState.items || []).length)
                            color: Theme.teal
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }
                }

                // account error banners
                Repeater {
                    model: root.problems

                    delegate: Rectangle {
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: problemText.implicitHeight + 12
                        radius: 8
                        color: modelData.status === "offline"
                            ? Theme.alpha(Theme.yellow, 0.10)
                            : Theme.alpha(Theme.red, 0.12)
                        border.width: 1
                        border.color: modelData.status === "offline"
                            ? Theme.alpha(Theme.yellow, 0.35)
                            : Theme.alpha(Theme.red, 0.4)

                        Text {
                            id: problemText
                            x: 9
                            y: 6
                            width: parent.width - 18
                            text: (modelData.label || modelData.email) + ": "
                                + (modelData.error || modelData.status)
                            color: modelData.status === "offline" ? Theme.yellow : Theme.red
                            font.family: Theme.font
                            font.pixelSize: 10
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                        }
                    }
                }

                // ── search ────────────────────────────────────────────
                Rectangle {
                    id: searchBox

                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 13
                    color: Theme.alpha(Theme.bg, 0.74)
                    border.width: 1
                    border.color: inp.activeFocus ? Theme.accent : Theme.alpha(Theme.fg, 0.14)

                    Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            text: "󰍉"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 15
                        }

                        TextInput {
                            id: inp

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
                                visible: inp.text.length === 0
                                text: "search sender, subject, snippet…"
                                color: Theme.dim
                                font: inp.font
                            }

                            onTextChanged: root.query = text

                            Keys.onPressed: (event) => {
                                if (event.key === Qt.Key_Escape) {
                                    root.dismiss()
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Down) {
                                    root.moveSelection(1)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Up) {
                                    root.moveSelection(-1)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_PageDown) {
                                    root.moveSelection(8)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_PageUp) {
                                    root.moveSelection(-8)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.openSelected()
                                    event.accepted = true
                                } else if (event.key === Qt.Key_R
                                        && (event.modifiers & Qt.ControlModifier)) {
                                    root.toggleReadSelected()
                                    event.accepted = true
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.fg, 0.10)
                }

                // ── list + preview ────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    // left: message list
                    Rectangle {
                        id: listPane

                        Layout.preferredWidth: root.listW
                        Layout.fillHeight: true
                        radius: 16
                        color: Theme.alpha(Theme.bg, 0.56)
                        border.width: 1
                        border.color: Theme.alpha(Theme.fg, 0.08)
                        clip: true

                        ListView {
                            id: listView

                            anchors.fill: parent
                            anchors.margins: 8
                            clip: true
                            spacing: 6
                            model: root.filtered
                            currentIndex: root.selectedIndex
                            boundsBehavior: Flickable.StopAtBounds
                            section.property: "sectionLabel"
                            section.delegate: Item {
                                width: listView.width
                                height: 32

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: section
                                    color: section === "Today" ? Theme.accent : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                    font.letterSpacing: 0.8
                                }
                            }

                            delegate: Rectangle {
                                id: row

                                required property int index
                                required property var modelData

                                readonly property bool current: row.index === root.selectedIndex
                                readonly property color hue: root.accountColor(row.modelData.account)

                                width: listView.width
                                height: 84
                                radius: 12
                                color: row.current
                                    ? Theme.alpha(Theme.accent, 0.22)
                                    : (rowHover.hovered ? Theme.alpha(Theme.fg, 0.06)
                                        : (row.modelData.fresh
                                            ? Theme.alpha(Theme.teal, 0.07) : "transparent"))
                                border.width: row.current ? 1 : 0
                                border.color: Theme.alpha(Theme.accent, 0.50)

                                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                                HoverHandler { id: rowHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectId(row.modelData.id)
                                    onDoubleClicked: {
                                        root.selectId(row.modelData.id)
                                        root.openSelected()
                                    }
                                }

                                Column {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 9
                                    spacing: 4

                                    RowLayout {
                                        width: parent.width
                                        spacing: 6

                                        Rectangle {
                                            Layout.alignment: Qt.AlignVCenter
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: row.modelData.unread ? row.hue : "transparent"
                                            border.width: row.modelData.unread ? 0 : 1
                                            border.color: Theme.alpha(Theme.fg, 0.18)
                                        }
                                        Rectangle {
                                            visible: root.filter === ""
                                            Layout.alignment: Qt.AlignVCenter
                                            width: acctText.implicitWidth + 10
                                            height: 17
                                            radius: 5
                                            color: Theme.alpha(row.hue, 0.15)
                                            Text {
                                                id: acctText
                                                anchors.centerIn: parent
                                                text: row.modelData.label
                                                    || root.accountLabel(row.modelData.account)
                                                color: row.hue
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            text: row.modelData.sender_name
                                                || row.modelData.sender || "(unknown)"
                                            color: row.modelData.unread ? Theme.fg : Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            font.bold: row.modelData.unread
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            visible: (row.modelData.otp || "") !== ""
                                            Layout.alignment: Qt.AlignVCenter
                                            width: otpTag.implicitWidth + 8
                                            height: 16
                                            radius: 5
                                            color: Theme.alpha(Theme.yellow, 0.15)
                                            Text {
                                                id: otpTag
                                                anchors.centerIn: parent
                                                text: "OTP"
                                                color: Theme.yellow
                                                font.family: Theme.font
                                                font.pixelSize: 8
                                                font.bold: true
                                            }
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: root.clockText(row.modelData.received_at)
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        text: row.modelData.subject || "(no subject)"
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                        font.bold: row.modelData.unread || row.modelData.fresh
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        width: parent.width
                                        text: row.modelData.snippet || ""
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }

                        // empty / loading state
                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            visible: root.filtered.length === 0

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: MailState.ready ? "󰇮" : "󰇙"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 30
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: !MailState.ready ? "loading mail…"
                                    : (root.query.trim() !== "" || root.filter !== ""
                                        ? "no matching mail"
                                        : "no recent mail")
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 12
                            }
                        }
                    }

                    // right: preview pane
                    Rectangle {
                        id: previewPane

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 16
                        color: Theme.alpha(Theme.bg, 0.52)
                        border.width: 1
                        border.color: Theme.alpha(Theme.fg, 0.08)
                        clip: true

                        ColumnLayout {
                            id: previewBody

                            anchors.fill: parent
                            anchors.margins: 22
                            spacing: 12
                            visible: root.currentItem !== null

                            readonly property var item: root.currentItem || ({})

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 7

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    width: prevAcct.implicitWidth + 12
                                    height: 21
                                    radius: 6
                                    color: Theme.alpha(
                                        root.accountColor(previewBody.item.account), 0.16)
                                    Text {
                                        id: prevAcct
                                        anchors.centerIn: parent
                                        text: (previewBody.item.label
                                            || root.accountLabel(previewBody.item.account) || "")
                                        color: root.accountColor(previewBody.item.account)
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: (previewBody.item.sender_name || "")
                                        + (previewBody.item.sender
                                            && previewBody.item.sender !== previewBody.item.sender_name
                                            ? " <" + previewBody.item.sender + ">" : "")
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    text: root.clockText(previewBody.item.received_at)
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: previewBody.item.subject || "(no subject)"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 19
                                font.bold: true
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.fullTime(previewBody.item.received_at)
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 8

                                // OTP copy
                                Rectangle {
                                    visible: (previewBody.item.otp || "") !== ""
                                    readonly property bool copied:
                                        root.copiedId === String(previewBody.item.id)
                                    width: otpRow.implicitWidth + 26
                                    height: 36
                                    radius: 10
                                    color: copied
                                        ? Theme.alpha(Theme.teal, 0.20)
                                        : Theme.alpha(Theme.yellow, 0.13)
                                    border.width: 1
                                    border.color: copied
                                        ? Theme.alpha(Theme.teal, 0.6)
                                        : Theme.alpha(Theme.yellow, 0.38)

                                    Row {
                                        id: otpRow
                                        anchors.centerIn: parent
                                        spacing: 7

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: parent.parent.copied ? "COPIED" : "OTP"
                                            color: parent.parent.copied ? Theme.teal : Theme.yellow
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: previewBody.item.otp || ""
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 17
                                            font.bold: true
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: parent.parent.copied ? "✓" : "copy"
                                            color: parent.parent.copied ? Theme.teal : Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                        }
                                    }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.copyOtp(previewBody.item)
                                    }
                                }

                                // mark read / unread
                                Rectangle {
                                    width: readRow.implicitWidth + 24
                                    height: 36
                                    radius: 10
                                    color: readHover.hovered
                                        ? Theme.alpha(Theme.teal, 0.16)
                                        : Theme.alpha(Theme.fg, 0.055)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.fg, 0.14)

                                    Row {
                                        id: readRow
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: previewBody.item.unread ? "✓" : "↺"
                                            color: Theme.teal
                                            font.family: Theme.font
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: previewBody.item.unread ? "Mark read" : "Mark unread"
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                        }
                                    }
                                    HoverHandler { id: readHover; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleReadSelected()
                                    }
                                }

                                // open in Gmail
                                Rectangle {
                                    width: openRow.implicitWidth + 24
                                    height: 36
                                    radius: 10
                                    color: openHover.hovered
                                        ? Theme.alpha(Theme.accent, 0.22)
                                        : Theme.alpha(Theme.accent, 0.12)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.accent, 0.35)

                                    Row {
                                        id: openRow
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "↗"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Open in Gmail"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                    HoverHandler { id: openHover; cursorShape: Qt.PointingHandCursor }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openSelected()
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: Theme.alpha(Theme.fg, 0.10)
                            }

                            Flickable {
                                id: bodyFlick

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                contentWidth: width
                                contentHeight: bodyText.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds

                                Text {
                                    id: bodyText

                                    width: bodyFlick.width
                                    text: root.previewKind === "loading"
                                        ? "loading…"
                                        : (root.previewKind === "error"
                                            ? (root.previewError || "could not load preview")
                                            : (root.previewKind === "text"
                                                ? (root.previewText !== ""
                                                    ? root.previewText
                                                    : "(no text preview)")
                                                : ""))
                                    color: root.previewKind === "error"
                                        ? Theme.red
                                        : (root.previewKind === "text" && root.previewText !== ""
                                            ? Theme.fg : Theme.muted)
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                    lineHeight: 1.5
                                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            visible: root.currentItem === null

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "󰇮"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 32
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: !MailState.ready
                                    ? "starting mail sync…"
                                    : (root.query.trim() !== "" || root.filter !== ""
                                        ? "no mail matches the current filter"
                                        : "select a mail to preview")
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 12
                            }
                        }
                    }
                }

                // ── footer ────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    height: 20
                    spacing: 12

                    Text {
                        text: "↑↓ select · Enter open in Gmail · Ctrl+R read/unread · Esc close"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: root.filtered.length > 0
                        text: (root.selectedIndex + 1) + " / " + root.filtered.length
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
    }
}
