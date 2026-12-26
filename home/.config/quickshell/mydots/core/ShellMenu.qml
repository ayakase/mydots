// ShellMenu.qml — the one control drawer (Super+U). It slides in from the
// left and has two tabs that slide horizontally into each other:
//
//   * Custom (first, default) — colours, layouts and wallpaper style. Hover
//               does nothing; clicking a tile (or ↑↓←→ + Enter for palettes)
//               commits it. Window borders + kitty follow the palette commit.
//   * System — live hardware + pointer controls (ShellSystemTab): screen and
//               keyboard backlight, output/mic volume, mouse/touchpad speed,
//               touchpad scroll and switches. No commit step.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/state.py")
        .toString().replace("file://", "")

    property string scrollTarget: "top"
    // active tab ("custom" | "system"); Custom is first (slide 0), System
    // second (slide 1). The last chosen tab is remembered in
    // ~/.local/state/mydots/mydots.db (`shell_menu` key).
    property string tab: "custom"
    property real tabSlide: 0
    property bool tabLoaded: false
    property bool tabTouched: false

    readonly property alias open: life.open
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    SurfaceState {
        id: life
        openDuration: Motion.slow
        closeDuration: Motion.normal
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onOpened: root.applyScroll()
        onClosed: root.cursor = root.committedIndex()
    }

    // palette cursor: arrow keys move the highlight; nothing applies until
    // a tile is clicked or Enter commits the highlighted palette
    property int cursor: -1

    readonly property int cardW: 440
    readonly property int pad: 18
    readonly property int contentW: root.cardW - root.pad * 2

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    // 9 presets + the custom palette
    readonly property var paletteItems: {
        const out = []
        for (let i = 0; i < Colorway.presets.length; ++i) {
            const p = Colorway.presets[i]
            out.push({
                id: p.id, kind: "preset", label: p.label, family: p.family,
                bg: p.bg, accent: p.accent, fg: p.fg, teal: p.teal
            })
        }
        const c = Colorway.customTokens()
        out.push({
            id: "custom", kind: "custom", label: "Custom", family: "custom",
            bg: c.bg, accent: c.accent, fg: c.fg, teal: c.teal
        })
        return out
    }

    readonly property var layoutSections: [
        { key: "bar", title: "TOP BAR", note: "switches live", options: ShellLayout.barOptions, current: ShellLayout.bar },
        { key: "launcher", title: "LAUNCHER", note: "Super+A / Super+Tab", options: ShellLayout.launcherOptions, current: ShellLayout.launcher },
        { key: "power", title: "POWER MENU", note: "Ctrl+Alt+Delete", options: ShellLayout.powerOptions, current: ShellLayout.power }
    ]

    function isPaletteActive(it) {
        return it.id === "custom" ? Colorway.id === "custom" : Colorway.id === it.id
    }

    function committedIndex() {
        for (let i = 0; i < root.paletteItems.length; ++i)
            if (root.isPaletteActive(root.paletteItems[i])) return i
        return -1
    }

    function commitPalette(it) {
        if (!it) return
        if (it.kind === "custom") Colorway.applyCustom(Colorway.custom.base, Colorway.custom.accent)
        else Colorway.applyId(it.id)
        root.cursor = root.committedIndex()
    }

    function navigatePalette(delta) {
        const n = root.paletteItems.length
        if (n === 0) return
        let i = root.cursor
        if (i < 0) i = root.committedIndex()
        i = (i + delta + n) % n
        root.cursor = i
    }

    function commitCustom(base, accent) {
        Colorway.applyCustom(base, accent)
        root.cursor = root.committedIndex()
    }

    function commitLayout(part, id) {
        ShellLayout.setPart(part, id)
    }

    function applyScroll() {
        if (!life.open) return
        const y = root.scrollTarget === "layout"
            ? layoutStart.mapToItem(contentColumn, 0, 0).y - 6 : 0
        const maxY = Math.max(0, flick.contentHeight - flick.height)
        flick.contentY = Math.max(0, Math.min(maxY, y))
    }

    function saveTab() {
        tabSaveProc.command = ["python3", root.scriptPath, "set", "shell_menu",
            JSON.stringify({ "tab": root.tab })]
        tabSaveProc.running = true
    }

    // Slide between the Custom and System pages. The leading tab indicator
    // and the two pages share `tabSlide` (Custom 0 ←→ System 1), so one
    // animation moves both; the chosen tab is remembered across opens.
    function setTab(next, animate, remember) {
        if (next !== "system" && next !== "custom") return
        const changed = root.tab !== next
        root.tab = next
        const target = next === "system" ? 1 : 0
        tabAnim.stop()
        if (animate && !Motion.reduced && Math.abs(root.tabSlide - target) > 0.0001) {
            tabAnim.from = root.tabSlide
            tabAnim.to = target
            tabAnim.duration = Motion.dur(Motion.slow)
            tabAnim.start()
        } else {
            root.tabSlide = target
        }
        if (changed) {
            root.cursor = root.committedIndex()
            root.scrollTarget = "top"
            flick.contentY = 0
        }
        if (remember !== false) {
            root.tabTouched = true
            if (changed) root.saveTab()
        }
    }

    function toggleTab() {
        if (!life.open) return
        root.setTab(root.tab === "custom" ? "system" : "custom", true)
    }

    function show(section) {
        // empty section = Super+U = last remembered tab
        let targetTab = root.tab
        let scroll = "top"
        if (section === "system") {
            targetTab = "system"
        } else if (section === "custom" || section === "colours") {
            targetTab = "custom"
        } else if (section === "layout") {
            targetTab = "custom"
            scroll = "layout"
        }
        root.setTab(targetTab, false, true)
        root.scrollTarget = scroll
        root.cursor = root.committedIndex()
        life.show()
        Qt.callLater(root.applyScroll)
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        life.hide()
    }

    function toggle(section) {
        if (life.open) root.dismiss()
        else root.show(section)
    }

    NumberAnimation {
        id: tabAnim
        target: root
        property: "tabSlide"
        duration: Motion.dur(Motion.slow)
        easing.type: Motion.enter
    }

    property Process tabLoadProc: Process {
        command: ["python3", root.scriptPath, "get", "shell_menu"]
        stdout: StdioCollector {
            onStreamFinished: {
                let saved = ""
                try {
                    const s = JSON.parse(this.text.trim())
                    if (s && (s.tab === "system" || s.tab === "custom")) saved = s.tab
                } catch (e) {}
                if (saved !== "" && !root.tabTouched) {
                    root.tab = saved
                    root.tabSlide = saved === "system" ? 1 : 0
                }
                root.tabLoaded = true
            }
        }
    }

    property Process tabSaveProc: Process { command: [] }

    Component.onCompleted: root.tabLoadProc.running = true

    PanelWindow {
        id: win

        visible: life.shown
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
        WlrLayershell.namespace: "quickshell-layout"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Escape"; onActivated: root.dismiss() }
        Shortcut { sequence: "Tab"; onActivated: root.toggleTab() }
        Shortcut { sequence: "Backtab"; onActivated: root.toggleTab() }
        Shortcut {
            sequence: "Left"
            onActivated: if (root.tab === "custom") root.navigatePalette(-1)
        }
        Shortcut {
            sequence: "Right"
            onActivated: if (root.tab === "custom") root.navigatePalette(1)
        }
        Shortcut {
            sequence: "Up"
            onActivated: if (root.tab === "custom") root.navigatePalette(-2)
        }
        Shortcut {
            sequence: "Down"
            onActivated: if (root.tab === "custom") root.navigatePalette(2)
        }
        Shortcut {
            sequence: "Return"
            onActivated: if (root.tab === "custom" && root.cursor >= 0)
                root.commitPalette(root.paletteItems[root.cursor])
        }
        Shortcut {
            sequence: "Enter"
            onActivated: if (root.tab === "custom" && root.cursor >= 0)
                root.commitPalette(root.paletteItems[root.cursor])
        }
        Shortcut { sequence: "1"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[0]) }
        Shortcut { sequence: "2"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[1]) }
        Shortcut { sequence: "3"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[2]) }
        Shortcut { sequence: "4"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[3]) }
        Shortcut { sequence: "5"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[4]) }
        Shortcut { sequence: "6"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[5]) }
        Shortcut { sequence: "7"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[6]) }
        Shortcut { sequence: "8"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[7]) }
        Shortcut { sequence: "9"; onActivated: if (root.tab === "custom") root.commitPalette(root.paletteItems[8]) }

        // no scrim: the wallpaper stays visible behind the floating drawer
        MouseArea {
            anchors.fill: parent
            onClicked: if (life.open) root.dismiss()
        }

        Rectangle {
            id: card

            width: root.cardW
            height: Math.min(parent.height - ShellLayout.windowTop - 12,
                contentColumn.implicitHeight + root.pad * 2)
            x: Motion.lerp(-(root.cardW + 32), 12, life.progress)
            y: ShellLayout.windowTop
            radius: 10
            color: Theme.bg
            border.width: 1
            border.color: Theme.line
            opacity: Math.min(1, life.progress * 1.8)

            MouseArea { anchors.fill: parent }

            Flickable {
                id: flick

                anchors.fill: parent
                anchors.margins: root.pad
                contentWidth: width
                contentHeight: contentColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: !systemTab.dragging

                Column {
                    id: contentColumn

                    width: flick.width
                    spacing: 10

                    // ── header ─────────────────────────────────────────
                    RowLayout {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: "󰒓"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 15
                        }
                        Text {
                            text: "Shell"
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.tab === "system"
                                ? "drag to adjust · applies live"
                                : "click to apply"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                        Text {
                            text: "tab"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                        Text {
                            text: "esc"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.line
                    }

                    // ── tabs (Custom first, System second) ─────────────
                    Rectangle {
                        id: tabBar

                        width: parent.width
                        height: 38
                        radius: 12
                        color: Theme.alpha(Theme.fg, 0.035)
                        border.width: 1
                        border.color: Theme.line

                        readonly property real tabWidth: (width - 8) / 2

                        // sliding pill shared with the page slide
                        Rectangle {
                            x: 4 + root.tabSlide * tabBar.tabWidth
                            y: 4
                            width: tabBar.tabWidth
                            height: 30
                            radius: 9
                            color: Theme.alpha(Theme.accent, 0.16)
                            border.width: 1
                            border.color: Theme.accent
                        }

                        Item {
                            x: 4
                            y: 4
                            width: tabBar.tabWidth
                            height: 30

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "󰏘"
                                    color: root.tab === "custom" ? Theme.accent : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                }
                                Text {
                                    text: "Custom"
                                    color: root.tab === "custom" ? Theme.accent : Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: root.tab === "custom"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setTab("custom", true)
                            }
                        }

                        Item {
                            x: 4 + tabBar.tabWidth
                            y: 4
                            width: tabBar.tabWidth
                            height: 30

                            Row {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "󰒓"
                                    color: root.tab === "system" ? Theme.accent : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 12
                                }
                                Text {
                                    text: "System"
                                    color: root.tab === "system" ? Theme.accent : Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: root.tab === "system"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setTab("system", true)
                            }
                        }
                    }

                    // sliding pages: Custom (0) ←→ System (1) share tabSlide
                    Item {
                        id: pageHost

                        width: parent.width
                        clip: true
                        height: root.tab === "custom" ? customCol.implicitHeight : systemTab.implicitHeight

                        Behavior on height {
                            NumberAnimation { duration: Motion.dur(Motion.slow); easing.type: Motion.enter }
                        }

                        Item {
                            id: systemPage

                            width: pageHost.width
                            height: systemTab.implicitHeight
                            x: (1 - root.tabSlide) * pageHost.width
                            enabled: root.tab === "system"

                            ShellSystemTab {
                                id: systemTab
                                width: parent.width
                            }
                        }

                        Item {
                            id: customPage

                            width: pageHost.width
                            height: customCol.implicitHeight
                            x: -root.tabSlide * pageHost.width
                            enabled: root.tab === "custom"

                            Column {
                                id: customCol

                                width: parent.width
                                spacing: 10

                    // ── colours ────────────────────────────────────────
                    RowLayout {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: "COLOURS"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1.4
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "↑↓←→ select · ↵ apply"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                            horizontalAlignment: Text.AlignRight
                        }
                        Text {
                            text: Colorway.currentLabel
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    Grid {
                        id: paletteGrid

                        width: parent.width
                        columns: 2
                        spacing: 6

                        Repeater {
                            model: root.paletteItems

                            delegate: Rectangle {
                                id: palTile

                                required property var modelData
                                required property int index

                                readonly property var item: palTile.modelData
                                readonly property bool active: root.isPaletteActive(palTile.item)
                                readonly property bool focused: root.cursor === palTile.index

                                width: (paletteGrid.width - 6) / 2
                                height: 46
                                radius: 11
                                color: palTile.focused
                                    ? Theme.alpha(Theme.accent, 0.16)
                                    : (palTile.active
                                        ? Theme.alpha(Theme.accent, 0.10)
                                        : Theme.alpha(Theme.fg, 0.035))
                                border.width: 1
                                border.color: palTile.focused
                                    ? Theme.accent
                                    : (palTile.active ? Theme.accentSoft : Theme.line)

                                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                                // palette swatch
                                Rectangle {
                                    x: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 42
                                    height: 30
                                    radius: 8
                                    color: palTile.item.bg
                                    border.width: 1
                                    border.color: Theme.line

                                    Rectangle {
                                        x: 5
                                        y: 5
                                        width: 21
                                        height: 6
                                        radius: 3
                                        color: palTile.item.accent
                                    }
                                    Rectangle {
                                        x: 5
                                        y: 15
                                        width: 12
                                        height: 4
                                        radius: 2
                                        color: palTile.item.fg
                                        opacity: 0.6
                                    }
                                    Rectangle {
                                        x: 20
                                        y: 15
                                        width: 16
                                        height: 4
                                        radius: 2
                                        color: palTile.item.teal
                                        opacity: 0.85
                                    }
                                }

                                Text {
                                    x: 58
                                    y: 10
                                    width: parent.width - 66
                                    text: palTile.item.label
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: palTile.focused || palTile.active
                                    elide: Text.ElideRight
                                }

                                Text {
                                    x: 58
                                    y: 26
                                    width: parent.width - 66
                                    text: palTile.item.family
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: palMouse

                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.commitPalette(palTile.item)
                                }
                            }
                        }
                    }

                    // ── custom palette ─────────────────────────────────
                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [ { "id": "dark", "label": "Dark" }, { "id": "light", "label": "Light" } ]

                            delegate: Rectangle {
                                id: baseChip

                                required property var modelData

                                readonly property bool on: Colorway.id === "custom"
                                    && Colorway.custom.base === baseChip.modelData.id

                                width: 64
                                height: 28
                                radius: 9
                                color: baseChip.on
                                    ? Theme.alpha(Theme.accent, 0.20)
                                    : Theme.alpha(Theme.fg, 0.035)
                                border.width: 1
                                border.color: baseChip.on ? Theme.accent : Theme.line

                                Text {
                                    anchors.centerIn: parent
                                    text: baseChip.modelData.label
                                    color: baseChip.on ? Theme.accent : Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: baseChip.on
                                }

                                MouseArea {
                                    id: baseMouse

                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.commitCustom(baseChip.modelData.id, Colorway.custom.accent)
                                }
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: 5

                        Repeater {
                            model: Colorway.accentSwatches

                            delegate: Rectangle {
                                id: dot

                                required property var modelData

                                readonly property bool on: Colorway.id === "custom"
                                    && String(Colorway.custom.accent).toLowerCase()
                                    === String(dot.modelData).toLowerCase()

                                width: 22
                                height: 22
                                radius: 7
                                color: dot.modelData
                                border.width: dot.on ? 2 : 1
                                border.color: dot.on ? Theme.fg : Theme.line
                                MouseArea {
                                    id: dotMouse

                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.commitCustom(Colorway.custom.base, dot.modelData)
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: layoutStart

                        width: parent.width
                        height: 1
                        color: Theme.line
                    }

                    // ── layouts ────────────────────────────────────────
                    Repeater {
                        model: root.layoutSections

                        delegate: Column {
                            id: section

                            required property var modelData

                            width: contentColumn.width
                            spacing: 6

                            RowLayout {
                                width: parent.width
                                spacing: 8

                                Text {
                                    text: section.modelData.title
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: section.modelData.note
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8

                                Repeater {
                                    model: section.modelData.options

                                    delegate: Rectangle {
                                        id: optTile

                                        required property var modelData

                                        readonly property bool on: section.modelData.current === optTile.modelData.id

                                        width: (contentColumn.width - 16) / 3
                                        height: 46
                                        radius: 11
                                        color: optTile.on
                                            ? Theme.alpha(Theme.accent, 0.14)
                                            : Theme.alpha(Theme.fg, 0.03)
                                        border.width: 1
                                        border.color: optTile.on ? Theme.accent : Theme.line

                                        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                                        Text {
                                            x: 9
                                            y: 6
                                            width: parent.width - 14
                                            text: optTile.modelData.label
                                            color: optTile.on ? Theme.accent : Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: optTile.on
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            x: 9
                                            y: 23
                                            width: parent.width - 14
                                            text: optTile.modelData.desc
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 8
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            x: parent.width - 15
                                            y: 5
                                            visible: optTile.on
                                            text: "✓"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: optMouse

                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.commitLayout(section.modelData.key, optTile.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── wallpaper picker style ────────────────────────
                    Column {
                        width: contentColumn.width
                        spacing: 6

                        RowLayout {
                            width: parent.width
                            spacing: 8

                            Text {
                                text: "WALLPAPER"
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 1.4
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "Super+Shift+W · click to pick"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 9
                                horizontalAlignment: Text.AlignRight
                            }
                            Text {
                                text: WallpaperStyle.labelFor(WallpaperStyle.styleId)
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }

                        Grid {
                            id: wallpaperGrid

                            width: parent.width
                            columns: 2
                            spacing: 6

                            Repeater {
                                model: WallpaperStyle.styles

                                delegate: Rectangle {
                                    id: wpTile

                                    required property var modelData
                                    readonly property bool on: WallpaperStyle.styleId === wpTile.modelData.id

                                    width: (contentColumn.width - 6) / 2
                                    height: 42
                                    radius: 11
                                    color: wpTile.on
                                        ? Theme.alpha(Theme.accent, 0.14)
                                        : Theme.alpha(Theme.fg, 0.03)
                                    border.width: 1
                                    border.color: wpTile.on ? Theme.accent : Theme.line

                                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                                    Text {
                                        x: 9
                                        y: 6
                                        width: parent.width - 14
                                        text: wpTile.modelData.label
                                        color: wpTile.on ? Theme.accent : Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: wpTile.on
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        x: 9
                                        y: 23
                                        width: parent.width - 14
                                        text: wpTile.modelData.desc
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 8
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        x: parent.width - 15
                                        y: 5
                                        visible: wpTile.on
                                        text: "✓"
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: wpMouse

                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: WallpaperStyle.setStyle(wpTile.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    Item { width: 1; height: 2 }

                    Text {
                        width: parent.width
                        text: "saved automatically · layout preset: Sci-Fi / Aero / Sakura via IPC"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                        wrapMode: Text.Wrap
                    }
                            }
                        }
                    }
                }
            }
        }
    }
}
