// layouts/menus/cursor/Menu.qml — global cursor theme / size / Hyprland options
// and Windows cursor import, in a right-side drawer like Clipboard/Mail.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../core"

Scope {
    id: root

    readonly property int panelW: 940
    readonly property int edge: 16
    readonly property string script: Qt.resolvedUrl("../../../scripts/cursor.py")
        .toString().replace("file://", "")

    property string mode: "cursor"
    property bool hosted: true

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()

    property bool ready: false
    property string errorText: ""
    property string warningText: ""
    property string importMessage: ""
    property bool importBusy: false

    property string theme: "Bibata-Modern-Ice"
    property int size: 24
    property bool optHideKey: false
    property real optTimeout: 0
    property bool optHypr: true
    property var themes: []
    property var defaults: ({})
    property var sources: []
    property bool setBusy: false
    property var pendingPayload: null
    property bool pendingSync: false

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function applyState(payload, syncValues) {
        if (!payload || payload.ok !== true) {
            root.errorText = payload && payload.error
                ? String(payload.error) : "cursor query failed"
            return false
        }
        root.errorText = ""
        root.warningText = payload.warning ? String(payload.warning) : ""
        root.themes = payload.themes || []
        root.defaults = payload.defaults || root.defaults
        if (syncValues) {
            root.theme = String(payload.theme || root.theme)
            root.size = Math.max(16, Math.min(64, Number(payload.size) || 24))
            const o = payload.options || {}
            root.optHideKey = !!o.hide_on_key_press
            root.optTimeout = Number(o.inactive_timeout) || 0
            root.optHypr = o.enable_hyprcursor !== false
        }
        root.ready = true
        return true
    }

    function refreshState() {
        if (stateProc.running) return
        stateProc.running = true
    }

    function refreshSources() {
        if (sourcesProc.running) return
        sourcesProc.running = true
    }

    function currentPayload() {
        return JSON.stringify({
            theme: root.theme,
            size: root.size,
            options: {
                hide_on_key_press: root.optHideKey,
                inactive_timeout: root.optTimeout,
                enable_hyprcursor: root.optHypr
            }
        })
    }

    function startSet(payload, syncValues) {
        root.setBusy = true
        setProc.syncValues = !!syncValues
        setProc.command = ["python3", root.script, "set", payload]
        setProc.running = true
    }

    function enqueueSet(payload, syncValues) {
        if (setProc.running) {
            root.pendingPayload = payload
            root.pendingSync = !!syncValues
            return
        }
        root.startSet(payload, syncValues)
    }

    function handleSetResult(text, syncValues) {
        let payload = null
        try {
            payload = JSON.parse(text || "{}")
        } catch (e) {
            payload = null
        }
        root.setBusy = false
        if (payload) root.applyState(payload, syncValues)
        else root.errorText = "cursor update failed"
        if (root.pendingPayload !== null) {
            const next = root.pendingPayload
            const sync = root.pendingSync
            root.pendingPayload = null
            root.pendingSync = false
            root.startSet(next, sync)
        }
    }

    function applyTimerStop() {
        applyTimer.stop()
    }

    function applyNow() {
        applyTimer.stop()
        root.enqueueSet(root.currentPayload(), false)
    }

    function scheduleApply() {
        applyTimer.restart()
    }

    function selectTheme(name) {
        if (!name || name === root.theme) return
        root.theme = String(name)
        root.applyNow()
    }

    function setHideKey(value) {
        root.optHideKey = !!value
        root.applyNow()
    }

    function setHypr(value) {
        root.optHypr = !!value
        root.applyNow()
    }

    function doReset() {
        if (resetProc.running) return
        root.errorText = ""
        root.importMessage = ""
        resetProc.running = true
    }

    function doImport(path) {
        const p = String(path || "").trim()
        if (!p || importProc.running) return
        root.errorText = ""
        root.importMessage = ""
        root.importBusy = true
        importProc.command = ["python3", root.script, "import", p]
        importProc.running = true
    }

    function openWith(m, instant) {
        root.mode = "cursor"
        root.errorText = ""
        root.warningText = ""
        root.importMessage = ""
        root.importBusy = false
        root.pendingPayload = null
        root.pendingSync = false
        root.sources = []
        root.applyTimerStop()
        if (contentLoader.item) contentLoader.item.clearImportPath()
        if (instant === true) life.showNow()
        else life.show()
        Qt.callLater(function() { if (contentLoader.item) contentLoader.item.focusCatcher() })
        root.refreshState()
        root.refreshSources()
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
        root.sources = []
        root.importMessage = ""
        root.errorText = ""
        root.warningText = ""
        root.pendingPayload = null
        root.pendingSync = false
        root.surfaceIdle()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (life.shown) root.openWith(root.mode)
    }

    Timer {
        id: applyTimer
        interval: 160
        onTriggered: root.applyNow()
    }

    Process {
        id: stateProc

        command: ["python3", root.script, "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                let payload = null
                try {
                    payload = JSON.parse(this.text || "{}")
                } catch (e) {
                    payload = null
                }
                if (payload) root.applyState(payload, true)
                else root.errorText = "could not read cursor state"
            }
        }
    }

    Process {
        id: setProc

        property bool syncValues: false
        command: []
        stdout: StdioCollector {
            onStreamFinished: root.handleSetResult(this.text, setProc.syncValues)
        }
    }

    Process {
        id: resetProc

        command: ["python3", root.script, "reset"]
        stdout: StdioCollector {
            onStreamFinished: {
                let payload = null
                try {
                    payload = JSON.parse(this.text || "{}")
                } catch (e) {
                    payload = null
                }
                if (payload) root.applyState(payload, true)
                else root.errorText = "cursor reset failed"
            }
        }
    }

    Process {
        id: sourcesProc

        command: ["python3", root.script, "sources"]
        stdout: StdioCollector {
            onStreamFinished: {
                let payload = null
                try {
                    payload = JSON.parse(this.text || "{}")
                } catch (e) {
                    payload = null
                }
                root.sources = payload && payload.ok ? (payload.sources || []) : []
            }
        }
    }

    Process {
        id: importProc

        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                root.importBusy = false
                let payload = null
                try {
                    payload = JSON.parse(this.text || "{}")
                } catch (e) {
                    payload = null
                }
                if (payload && payload.ok === true) {
                    root.applyState(payload, true)
                    const info = payload.imported || {}
                    const roles = (info.roles || []).length
                    root.importMessage = "Imported " + roles + " cursor shapes → "
                        + (info.name || info.theme || "theme")
                    root.refreshSources()
                } else {
                    root.errorText = payload && payload.error
                        ? String(payload.error) : "cursor import failed"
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
        WlrLayershell.namespace: "quickshell-cursor"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            x: ShellLayout.railContentX - 2
            y: 0
            width: life.shown ? win.width - x : 0
            height: life.shown ? win.height : 0
        }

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
                        function clearImportPath() { pathInput.text = "" }
                        function focusCatcher() { keyCatcher.forceActiveFocus() }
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

            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: true
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        root.dismiss()
                        event.accepted = true
                    }
                }
            }

            ColumnLayout {
                id: body

                anchors.fill: parent
                anchors.margins: 22
                spacing: 12
                enabled: life.state === "open"

                // ── header ─────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "󰆿"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 18
                    }
                    Text {
                        text: "Cursor"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 16
                        font.bold: true
                    }
                    Text {
                        text: "global cursor theme, size & behaviour"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: curThemeLabel.implicitWidth + 20
                        Layout.preferredHeight: 28
                        radius: 9
                        color: Theme.alpha(Theme.accent, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.35)

                        Text {
                            id: curThemeLabel
                            anchors.centerIn: parent
                            text: root.theme + " · " + root.size + " px"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    Rectangle {
                        readonly property bool hot: resetHover.hovered
                        Layout.preferredWidth: resetLabel.implicitWidth + 22
                        Layout.preferredHeight: 28
                        radius: 9
                        color: hot ? Theme.alpha(Theme.yellow, 0.20) : Theme.alpha(Theme.fg, 0.05)
                        border.width: 1
                        border.color: hot ? Theme.alpha(Theme.yellow, 0.5) : Theme.line

                        HoverHandler { id: resetHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.doReset()
                        }
                        Row {
                            id: resetLabel
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "↺"
                                color: Theme.yellow
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Reset"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.fg, 0.10)
                }

                // ── left: themes + import | right: preview + controls ──
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    // ── left column ────────────────────────────────────
                    ColumnLayout {
                        Layout.preferredWidth: 300
                        Layout.fillHeight: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Themes"
                                color: Theme.teal
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                text: root.themes.length + " installed"
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                visible: root.setBusy
                                text: "applying…"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 16
                            color: Theme.alpha(Theme.bg, 0.56)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.08)
                            clip: true

                            ListView {
                                id: themeList

                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                spacing: 6
                                model: root.themes
                                boundsBehavior: Flickable.StopAtBounds

                                delegate: Rectangle {
                                    id: themeRow

                                    required property var modelData

                                    readonly property bool active: root.theme === themeRow.modelData.name
                                    readonly property color hue: Theme.teal

                                    width: themeList.width
                                    height: 58
                                    radius: 12
                                    color: active
                                        ? Theme.alpha(Theme.accent, 0.22)
                                        : (themeHover.hovered ? Theme.alpha(Theme.fg, 0.06)
                                            : Theme.alpha(Theme.fg, 0.025))
                                    border.width: active ? 1 : 0
                                    border.color: Theme.alpha(Theme.accent, 0.50)

                                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
                                    HoverHandler { id: themeHover; cursorShape: Qt.PointingHandCursor }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectTheme(themeRow.modelData.name)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 9

                                        Rectangle {
                                            Layout.preferredWidth: 30
                                            Layout.preferredHeight: 30
                                            radius: 9
                                            color: Theme.alpha(themeRow.active
                                                ? Theme.accent : Theme.fg, themeRow.active ? 0.18 : 0.06)
                                            border.width: 1
                                            border.color: themeRow.active
                                                ? Theme.alpha(Theme.accent, 0.45)
                                                : Theme.alpha(Theme.fg, 0.10)
                                            Text {
                                                anchors.centerIn: parent
                                                text: themeRow.active ? "󰆿" : "󰍽"
                                                color: themeRow.active ? Theme.accent : Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 13
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                Layout.fillWidth: true
                                                text: themeRow.modelData.label
                                                    || themeRow.modelData.name
                                                color: themeRow.active ? Theme.fg : Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.bold: themeRow.active
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: themeRow.modelData.name + " · "
                                                    + themeRow.modelData.source
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                            }
                                        }

                                        Rectangle {
                                            visible: themeRow.modelData.xcursor === true
                                            Layout.preferredWidth: xcTag.implicitWidth + 8
                                            Layout.preferredHeight: 16
                                            radius: 5
                                            color: Theme.alpha(Theme.teal, 0.13)
                                            Text {
                                                id: xcTag
                                                anchors.centerIn: parent
                                                text: "XC"
                                                color: Theme.teal
                                                font.family: Theme.font
                                                font.pixelSize: 8
                                                font.bold: true
                                            }
                                        }
                                        Rectangle {
                                            visible: themeRow.modelData.hyprcursor === true
                                            Layout.preferredWidth: hpTag.implicitWidth + 8
                                            Layout.preferredHeight: 16
                                            radius: 5
                                            color: Theme.alpha(Theme.accent, 0.13)
                                            Text {
                                                id: hpTag
                                                anchors.centerIn: parent
                                                text: "HP"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 8
                                                font.bold: true
                                            }
                                        }
                                        Text {
                                            visible: themeRow.active
                                            text: "✓"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 8
                                visible: root.themes.length === 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "󰆿"
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 28
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.ready ? "no cursor themes found" : "loading…"
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // import Windows cursors
                        Rectangle {
                            id: importPane

                            Layout.fillWidth: true
                            implicitHeight: importCol.implicitHeight + 24
                            radius: 14
                            color: Theme.alpha(Theme.bg, 0.46)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.08)

                            ColumnLayout {
                                id: importCol

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 7

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "Import Windows cursors"
                                        color: Theme.teal
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        readonly property bool hot: rescanHover.hovered
                                        Layout.preferredWidth: rescanLabel.implicitWidth + 16
                                        Layout.preferredHeight: 22
                                        radius: 7
                                        color: hot ? Theme.alpha(Theme.fg, 0.10)
                                            : Theme.alpha(Theme.fg, 0.04)
                                        border.width: 1
                                        border.color: Theme.line
                                        HoverHandler { id: rescanHover; cursorShape: Qt.PointingHandCursor }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.refreshSources()
                                        }
                                        Text {
                                            id: rescanLabel
                                            anchors.centerIn: parent
                                            text: "↻ Rescan"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: ".cur / .ani sets from Downloads, or paste a path to a .zip, folder or file."
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    wrapMode: Text.Wrap
                                }

                                Repeater {
                                    model: (root.sources || []).slice(0, 3)

                                    delegate: Rectangle {
                                        id: sourceRow

                                        required property var modelData
                                        readonly property bool hot: sourceHover.hovered

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 28
                                        radius: 8
                                        color: hot ? Theme.alpha(Theme.accent, 0.16)
                                            : Theme.alpha(Theme.fg, 0.04)
                                        border.width: 1
                                        border.color: hot ? Theme.alpha(Theme.accent, 0.45)
                                            : Theme.line

                                        HoverHandler { id: sourceHover; cursorShape: Qt.PointingHandCursor }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.doImport(sourceRow.modelData.path)
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 9
                                            anchors.rightMargin: 9
                                            spacing: 6
                                            Text {
                                                text: "↓"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: sourceRow.modelData.name
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                            }
                                            Text {
                                                text: sourceRow.modelData.count + " files"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 8
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        radius: 9
                                        color: Theme.alpha(Theme.bg, 0.72)
                                        border.width: 1
                                        border.color: pathInput.activeFocus
                                            ? Theme.accent : Theme.alpha(Theme.fg, 0.14)

                                        TextInput {
                                            id: pathInput

                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 30
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            selectionColor: Theme.accentSoft
                                            selectedTextColor: Theme.on
                                            clip: true

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: pathInput.text.length === 0
                                                text: "path to .zip / folder / .cur"
                                                color: Theme.dim
                                                font: pathInput.font
                                            }

                                            Keys.onPressed: (event) => {
                                                if (event.key === Qt.Key_Escape) {
                                                    root.dismiss()
                                                    event.accepted = true
                                                } else if (event.key === Qt.Key_Return
                                                        || event.key === Qt.Key_Enter) {
                                                    root.doImport(pathInput.text)
                                                    event.accepted = true
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        readonly property bool hot: importHover.hovered
                                        Layout.preferredWidth: importBtnLabel.implicitWidth + 20
                                        Layout.preferredHeight: 34
                                        radius: 9
                                        opacity: root.importBusy ? 0.55 : 1
                                        color: hot ? Theme.alpha(Theme.accent, 0.26)
                                            : Theme.alpha(Theme.accent, 0.14)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.accent, 0.42)

                                        HoverHandler { id: importHover; cursorShape: Qt.PointingHandCursor }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.doImport(pathInput.text)
                                        }
                                        Text {
                                            id: importBtnLabel
                                            anchors.centerIn: parent
                                            text: root.importBusy ? "Importing…" : "Import"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: root.importMessage !== ""
                                    text: root.importMessage
                                    color: Theme.teal
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }

                    // ── right column ───────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        // playground preview
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 360
                            radius: 16
                            color: Theme.alpha(Theme.bg, 0.52)
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.08)
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 18
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "Preview"
                                        color: Theme.teal
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "hover or drag — this is the real system cursor"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                    }
                                }

                                // text editing + link
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 56
                                        radius: 12
                                        color: Theme.alpha(Theme.bg, 0.72)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.fg, 0.14)

                                        HoverHandler { cursorShape: Qt.IBeamCursor }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 8

                                            Text {
                                                text: "Text editing"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 1
                                                Layout.preferredHeight: 20
                                                color: Theme.alpha(Theme.fg, 0.14)
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: "select text to see the I-beam cursor"
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 150
                                        Layout.preferredHeight: 56
                                        radius: 12
                                        color: Theme.alpha(Theme.teal, 0.10)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.teal, 0.30)

                                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Link / pointer"
                                            color: Theme.teal
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }

                                // move + misc shape tiles
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Repeater {
                                        model: [
                                            { label: "Move", shape: Qt.SizeAllCursor },
                                            { label: "Wait", shape: Qt.WaitCursor },
                                            { label: "Progress", shape: Qt.BusyCursor },
                                            { label: "Crosshair", shape: Qt.CrossCursor },
                                            { label: "Forbidden", shape: Qt.ForbiddenCursor }
                                        ]

                                        delegate: Rectangle {
                                            id: shapeTile

                                            required property var modelData

                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 54
                                            radius: 12
                                            color: tileHover.hovered
                                                ? Theme.alpha(Theme.accent, 0.14)
                                                : Theme.alpha(Theme.fg, 0.035)
                                            border.width: 1
                                            border.color: tileHover.hovered
                                                ? Theme.alpha(Theme.accent, 0.35)
                                                : Theme.alpha(Theme.fg, 0.08)

                                            HoverHandler {
                                                id: tileHover
                                                cursorShape: shapeTile.modelData.shape
                                            }
                                            Text {
                                                anchors.centerIn: parent
                                                text: shapeTile.modelData.label
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }

                                // resize edges & corners
                                Item {
                                    id: resizeArea

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.minimumHeight: 140

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 12
                                        color: Theme.alpha(Theme.fg, 0.025)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.fg, 0.10)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Resize: edges & corners"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                        }
                                    }

                                    // edges
                                    Rectangle {
                                        x: 0; y: 16
                                        width: 10; height: parent.height - 32
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeHorCursor }
                                    }
                                    Rectangle {
                                        x: parent.width - 10; y: 16
                                        width: 10; height: parent.height - 32
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeHorCursor }
                                    }
                                    Rectangle {
                                        x: 16; y: 0
                                        width: parent.width - 32; height: 10
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeVerCursor }
                                    }
                                    Rectangle {
                                        x: 16; y: parent.height - 10
                                        width: parent.width - 32; height: 10
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeVerCursor }
                                    }
                                    // corners
                                    Rectangle {
                                        x: 0; y: 0
                                        width: 16; height: 16
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeFDiagCursor }
                                    }
                                    Rectangle {
                                        x: parent.width - 16; y: parent.height - 16
                                        width: 16; height: 16
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeFDiagCursor }
                                    }
                                    Rectangle {
                                        x: parent.width - 16; y: 0
                                        width: 16; height: 16
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeBDiagCursor }
                                    }
                                    Rectangle {
                                        x: 0; y: parent.height - 16
                                        width: 16; height: 16
                                        color: "transparent"
                                        HoverHandler { cursorShape: Qt.SizeBDiagCursor }
                                    }
                                }

                                // drag / grab test
                                Item {
                                    id: dragArea

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 62
                                    clip: true

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 12
                                        color: Theme.alpha(Theme.fg, 0.025)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.fg, 0.08)
                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Drag the pill →"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                    }

                                    Rectangle {
                                        id: dragPill

                                        x: Math.max(170, dragArea.width - width - 16)
                                        y: 10
                                        width: 150
                                        height: 42
                                        radius: 12
                                        color: Theme.alpha(Theme.accent, 0.16)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.accent, 0.42)

                                        Component.onCompleted: x = Math.max(170, dragArea.width - width - 16)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "grab / grabbing"
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            drag.target: dragPill
                                            drag.axis: Drag.XAndYAxis
                                            drag.minimumX: 12
                                            drag.maximumX: dragArea.width - dragPill.width - 12
                                            drag.minimumY: 8
                                            drag.maximumY: dragArea.height - dragPill.height - 8
                                            cursorShape: pressed
                                                ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        }
                                    }
                                }
                            }
                        }

                        // size + timeout sliders
                        SliderRow {
                            Layout.fillWidth: true
                            icon: "󰆿"
                            label: "Cursor size"
                            value: root.size
                            min: 16
                            max: 64
                            step: 1
                            accent: Theme.accent
                            valueText: root.size + " px"
                            onEdited: (v) => {
                                root.size = Math.round(v)
                                root.scheduleApply()
                            }
                        }

                        SliderRow {
                            Layout.fillWidth: true
                            icon: "󰅐"
                            label: "Hide after inactivity"
                            value: root.optTimeout
                            min: 0
                            max: 10
                            step: 0.5
                            accent: Theme.yellow
                            valueText: root.optTimeout <= 0
                                ? "off" : root.optTimeout.toFixed(1) + " s"
                            onEdited: (v) => {
                                root.optTimeout = Math.round(v * 10) / 10
                                root.scheduleApply()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ToggleChip {
                                label: "Hide while typing"
                                on: root.optHideKey
                                onToggled: root.setHideKey(!root.optHideKey)
                            }
                            ToggleChip {
                                label: "Hyprcursor"
                                on: root.optHypr
                                onToggled: root.setHypr(!root.optHypr)
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.theme === "Bibata-Modern-Ice"
                                    ? "" : "theme: " + root.theme
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 9
                                elide: Text.ElideRight
                                Layout.maximumWidth: 210
                            }
                        }
                    }
                }

                // ── footer / status ────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    height: 20
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: root.errorText !== "" ? root.errorText
                            : (root.warningText !== "" ? root.warningText
                                : "Click a theme to apply live · changes saved in hyprland.lua · Esc close")
                        color: root.errorText !== "" ? Theme.red
                            : (root.warningText !== "" ? Theme.yellow : Theme.muted)
                        font.family: Theme.font
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: root.ready
                        text: root.theme + " · " + root.size + " px"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                        elide: Text.ElideRight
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
