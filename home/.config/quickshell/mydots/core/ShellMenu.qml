// ShellMenu.qml — the Super+U control drawer. Two pages sharing a horizontal
// slide: Color (palettes + custom colours) and Appearance (panel overlay,
// layouts, wallpaper style). Hardware + pointer controls live in the top-bar
// quick settings panel.
//
// Keyboard: arrows move inside the focused section, Tab / Shift+Tab jump to
// the next / previous section, Enter activates, Shift+Super+U cycles tabs.
// Hover never previews or applies anything.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/state.py")
        .toString().replace("file://", "")

    signal editBar()

    property string scrollTarget: "top"
    property string tab: "color"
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
        onClosed: { root.cursor = root.committedIndex() }
    }

    // Color/Appearance tab keyboard focus
    property int cursor: -1
    property string focusArea: "colours"
    property int focusIndex: 0
    property int customRow: 0
    property int customCol: 0
    readonly property var colorSections: Aura.available
        ? ["colours", "custom", "aura"]
        : ["colours", "custom"]
    readonly property var appearanceSections: [
        "overlay", "bar", "baredit", "launcher", "power", "wallpaper"
    ]
    readonly property var baseChoices: [
        { id: "dark", label: "Dark" },
        { id: "light", label: "Light" }
    ]

    readonly property int cardW: 440
    readonly property int pad: 18
    readonly property int contentW: root.cardW - root.pad * 2

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    readonly property var paletteItems: {
        const out = []
        for (let i = 0; i < Colorway.presets.length; ++i) {
            const p = Colorway.presets[i]
            out.push({
                id: p.id, kind: "preset", label: p.label,
                bg: p.bg, accent: p.accent, fg: p.fg, teal: p.teal
            })
        }
        const c = Colorway.customTokens()
        out.push({
            id: "custom", kind: "custom", label: "Custom",
            bg: c.bg, accent: c.accent, fg: c.fg, teal: c.teal
        })
        return out
    }

    readonly property var layoutSections: [
        { key: "launcher", title: "LAUNCHER", options: ShellLayout.launcherOptions, current: ShellLayout.launcher },
        { key: "power", title: "POWER MENU", options: ShellLayout.powerOptions, current: ShellLayout.power }
    ]

    function isPaletteActive(it) {
        return it.id === "custom" ? Colorway.id === "custom" : Colorway.id === it.id
    }

    function committedIndex() {
        for (let i = 0; i < root.paletteItems.length; ++i)
            if (root.isPaletteActive(root.paletteItems[i])) return i
        return -1
    }

    function optionListFor(part) {
        if (part === "bar") return BarConfig.variantList
        if (part === "launcher") return ShellLayout.launcherOptions
        if (part === "power") return ShellLayout.powerOptions
        return []
    }

    function currentOptionIndex(part) {
        const list = root.optionListFor(part)
        if (!list || list.length === 0) return 0
        if (part === "bar") {
            const active = list.findIndex(o => o.active)
            return active >= 0 ? active : 0
        }
        const cur = part === "launcher" ? ShellLayout.launcher : ShellLayout.power
        const idx = list.findIndex(o => o.id === cur)
        return idx >= 0 ? idx : 0
    }

    function currentWallpaperIndex() {
        const list = WallpaperStyle.styles
        const idx = list.findIndex(o => o.id === WallpaperStyle.styleId)
        return idx >= 0 ? idx : 0
    }

    function scrollToItem(item) {
        if (!item || !flick) return
        const p = item.mapToItem(contentColumn, 0, 0)
        const top = p.y - 6
        const bottom = p.y + item.height + 6
        const viewTop = flick.contentY
        const viewBottom = viewTop + flick.height
        const maxY = Math.max(0, flick.contentHeight - flick.height)
        if (top < viewTop) flick.contentY = Math.max(0, Math.min(maxY, top))
        else if (bottom > viewBottom) flick.contentY = Math.max(0, Math.min(maxY, bottom - flick.height))
    }

    function ensureFocusVisible() {
        if (root.tab === "color") {
            if (root.focusArea === "custom") root.scrollToItem(customAnchor)
            else if (root.focusArea === "aura") root.scrollToItem(auraSection)
            else root.scrollToItem(coloursAnchor)
            return
        }
        if (root.focusArea === "overlay") root.scrollToItem(overlayAnchor)
        else if (root.focusArea === "wallpaper") root.scrollToItem(wallpaperAnchor)
        else if (root.focusArea === "bar" || root.focusArea === "baredit")
            root.scrollToItem(barAnchor)
        else root.scrollToItem(layoutStart)
    }

    function setFocusArea(area, index) {
        if (area === "overlay") {
            root.focusArea = "overlay"
            root.focusIndex = 0
        } else if (area === "colours") {
            root.focusArea = "colours"
            if (index !== undefined && index >= 0) root.cursor = index
            else if (root.cursor < 0) root.cursor = Math.max(0, root.committedIndex())
        } else if (area === "custom") {
            root.focusArea = "custom"
            if (index !== undefined && index >= 0) {
                if (index < root.baseChoices.length) {
                    root.customRow = 0
                    root.customCol = index
                } else {
                    root.customRow = 1
                    root.customCol = index - root.baseChoices.length
                }
            } else {
                root.customRow = Colorway.custom.base === "light" ? 1 : 0
                root.customCol = 0
            }
        } else if (area === "aura") {
            root.focusArea = "aura"
            root.focusIndex = 0
            auraSection.resetFocus()
        } else if (area === "wallpaper") {
            root.focusArea = "wallpaper"
            root.focusIndex = index !== undefined ? index : root.currentWallpaperIndex()
        } else if (area === "baredit") {
            root.focusArea = "baredit"
            root.focusIndex = 0
        } else if (area === "bar" || area === "launcher" || area === "power") {
            root.focusArea = area
            root.focusIndex = index !== undefined ? index : root.currentOptionIndex(area)
        }
        Qt.callLater(root.ensureFocusVisible)
    }

    function commitPalette(it) {
        if (!it) return
        if (it.kind === "custom") Colorway.applyCustom(Colorway.custom.base, Colorway.custom.accent)
        else Colorway.applyId(it.id)
        root.focusArea = "colours"
        root.cursor = root.committedIndex()
    }

    function navigatePalette(delta) {
        const n = root.paletteItems.length
        if (n === 0) return
        const base = root.cursor < 0 ? Math.max(0, root.committedIndex()) : root.cursor
        root.cursor = ((base + delta) % n + n) % n
    }

    function commitCustom(base, accent) {
        Colorway.applyCustom(base, accent)
        root.cursor = root.committedIndex()
    }

    function commitLayout(part, id, index) {
        if (part === "bar") {
            BarConfig.setActive(id)
            root.focusArea = "bar"
            root.focusIndex = index !== undefined ? index : root.currentOptionIndex("bar")
            return
        }
        ShellLayout.setPart(part, id)
        root.focusArea = part
        root.focusIndex = index !== undefined ? index : root.currentOptionIndex(part)
    }

    function nextSection(delta) {
        const list = root.tab === "color" ? root.colorSections : root.appearanceSections
        let i = list.indexOf(root.focusArea)
        if (i < 0) i = 0
        const n = list.length
        i = ((i + delta) % n + n) % n
        root.setFocusArea(list[i])
    }

    function arrowCustom(dx, dy) {
        if (root.focusArea === "colours") {
            if (dx !== 0) root.navigatePalette(dx)
            else if (dy !== 0) root.navigatePalette(dy * 2)
        } else if (root.focusArea === "custom") {
            if (dx !== 0) {
                if (root.customRow === 0)
                    root.customCol = ((root.customCol + dx) % root.baseChoices.length
                        + root.baseChoices.length) % root.baseChoices.length
                else {
                    const n = Colorway.accentSwatches.length
                    root.customCol = ((root.customCol + dx) % n + n) % n
                }
            } else if (dy !== 0) {
                if (root.customRow === 0) {
                    root.customRow = 1
                    root.customCol = 0
                } else {
                    root.customRow = 0
                    root.customCol = Math.min(root.customCol, root.baseChoices.length - 1)
                }
            }
        } else if (root.focusArea === "aura") {
            if (dx !== 0) auraSection.adjust(dx > 0 ? 1 : -1, "normal")
            else if (dy !== 0) auraSection.moveControl(dy)
        } else if (root.focusArea === "bar" || root.focusArea === "launcher"
                || root.focusArea === "power") {
            const list = root.optionListFor(root.focusArea)
            if (!list || list.length === 0) return
            const d = dx !== 0 ? dx : dy
            root.focusIndex = Math.max(0, Math.min(list.length - 1, root.focusIndex + d))
        } else if (root.focusArea === "wallpaper") {
            const n = WallpaperStyle.styles.length
            if (dx !== 0) root.focusIndex = Math.max(0, Math.min(n - 1, root.focusIndex + dx))
            else if (dy !== 0) root.focusIndex = Math.max(0, Math.min(n - 1, root.focusIndex + dy * 2))
        }
    }

    function activateFocus() {
        if (root.focusArea === "overlay") {
            OverlayPrefs.toggle()
        } else if (root.focusArea === "baredit") {
            root.editBar()
        } else if (root.focusArea === "colours") {
            if (root.cursor >= 0) root.commitPalette(root.paletteItems[root.cursor])
        } else if (root.focusArea === "custom") {
            if (root.customRow === 0)
                root.commitCustom(root.baseChoices[root.customCol].id, Colorway.custom.accent)
            else
                root.commitCustom(Colorway.custom.base, Colorway.accentSwatches[root.customCol])
        } else if (root.focusArea === "aura") {
            auraSection.activate()
        } else if (root.focusArea === "bar" || root.focusArea === "launcher"
                || root.focusArea === "power") {
            const list = root.optionListFor(root.focusArea)
            if (list && list[root.focusIndex])
                root.commitLayout(root.focusArea, list[root.focusIndex].id, root.focusIndex)
        } else if (root.focusArea === "wallpaper") {
            const list = WallpaperStyle.styles
            if (list[root.focusIndex])
                WallpaperStyle.setStyle(list[root.focusIndex].id)
        }
    }

    function navLeft() { root.arrowCustom(-1, 0) }
    function navRight() { root.arrowCustom(1, 0) }
    function navUp() { root.arrowCustom(0, -1) }
    function navDown() { root.arrowCustom(0, 1) }
    function navCoarse(dx, dy) { root.arrowCustom(dx, dy) }
    function navExtreme(dx, dy) { root.arrowCustom(dx, dy) }
    function activateCurrent() { root.activateFocus() }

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

    function normalizeTab(name) {
        if (name === "color" || name === "colours" || name === "custom") return "color"
        if (name === "appearance") return "appearance"
        if (name === "system") return "color"
        return ""
    }

    function tabIndex(name) {
        if (name === "appearance") return 1
        return 0
    }

    function setTab(next, animate, remember) {
        next = root.normalizeTab(next)
        if (next === "") return
        const changed = root.tab !== next
        root.tab = next
        const target = root.tabIndex(next)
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
            if (next === "color") {
                root.focusArea = "colours"
                root.cursor = root.committedIndex()
                Aura.refresh()
            } else {
                root.focusArea = "overlay"
                root.focusIndex = 0
            }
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
        const order = ["color", "appearance"]
        const i = Math.max(0, order.indexOf(root.tab))
        root.setTab(order[(i + 1) % order.length], true)
    }

    function show(section) {
        const sec = section || ""
        if (sec === "system") {
            if (life.open || life.shown) root.dismiss()
            Panels.toggle("quick")
            return
        }
        let targetTab = root.tab
        let scroll = "top"
        let focus = ""
        if (sec === "color" || sec === "colours" || sec === "custom") {
            targetTab = "color"
            focus = sec === "custom" ? "custom" : "colours"
        } else if (sec === "appearance" || sec === "layout") {
            targetTab = "appearance"
            focus = sec === "layout" ? "launcher" : "overlay"
            if (sec === "layout") scroll = "layout"
        }
        root.setTab(targetTab, false, true)
        root.scrollTarget = scroll
        if (targetTab === "color") Aura.refresh()
        if (targetTab === "color") {
            root.cursor = root.committedIndex()
            root.focusIndex = 0
            if (focus === "custom") {
                root.focusArea = "custom"
                root.customRow = Colorway.custom.base === "light" ? 1 : 0
                root.customCol = 0
            } else {
                root.focusArea = "colours"
            }
        } else {
            root.focusArea = focus === "launcher" ? "launcher" : "overlay"
            root.focusIndex = root.focusArea === "launcher"
                ? root.currentOptionIndex("launcher") : 0
        }
        life.show()
        Qt.callLater(function() {
            root.applyScroll()
            root.ensureFocusVisible()
        })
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
                let migrate = false
                try {
                    const s = JSON.parse(this.text.trim())
                    if (s && (s.tab === "system" || s.tab === "appearance"
                            || s.tab === "color" || s.tab === "custom")) {
                        saved = root.normalizeTab(s.tab)
                        migrate = s.tab !== saved
                    }
                } catch (e) {}
                if (saved !== "" && !root.tabTouched) {
                    root.tab = saved
                    root.tabSlide = root.tabIndex(saved)
                    if (migrate) root.saveTab()
                }
                root.tabLoaded = true
            }
        }
    }

    property Process tabSaveProc: Process { command: [] }

    Connections {
        target: Aura
        function onAvailableChanged() {
            if (!Aura.available && root.focusArea === "aura")
                root.setFocusArea("colours")
        }
    }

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
        Shortcut { sequence: "Tab"; onActivated: root.nextSection(1) }
        Shortcut { sequence: "Backtab"; onActivated: root.nextSection(-1) }
        Shortcut { sequence: "Meta+Shift+U"; onActivated: root.toggleTab() }
        Shortcut { sequence: "Left"; onActivated: root.navLeft() }
        Shortcut { sequence: "Right"; onActivated: root.navRight() }
        Shortcut { sequence: "Up"; onActivated: root.navUp() }
        Shortcut { sequence: "Down"; onActivated: root.navDown() }
        Shortcut { sequence: "Return"; onActivated: root.activateCurrent() }
        Shortcut { sequence: "Enter"; onActivated: root.activateCurrent() }
        Shortcut { sequence: "Shift+Left"; onActivated: root.navCoarse(-1, 0) }
        Shortcut { sequence: "Shift+Right"; onActivated: root.navCoarse(1, 0) }
        Shortcut { sequence: "Shift+Up"; onActivated: root.navCoarse(0, -1) }
        Shortcut { sequence: "Shift+Down"; onActivated: root.navCoarse(0, 1) }
        Shortcut { sequence: "Ctrl+Left"; onActivated: root.navExtreme(-1, 0) }
        Shortcut { sequence: "Ctrl+Right"; onActivated: root.navExtreme(1, 0) }
        Shortcut { sequence: "Ctrl+Up"; onActivated: root.navExtreme(0, -1) }
        Shortcut { sequence: "Ctrl+Down"; onActivated: root.navExtreme(0, 1) }
        Shortcut { sequence: "1"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[0]) }
        Shortcut { sequence: "2"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[1]) }
        Shortcut { sequence: "3"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[2]) }
        Shortcut { sequence: "4"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[3]) }
        Shortcut { sequence: "5"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[4]) }
        Shortcut { sequence: "6"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[5]) }
        Shortcut { sequence: "7"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[6]) }
        Shortcut { sequence: "8"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[7]) }
        Shortcut { sequence: "9"; onActivated: if (root.tab === "color") root.commitPalette(root.paletteItems[8]) }

        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0
        }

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
                        Item { Layout.fillWidth: true }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.line
                    }

                    // ── tabs ───────────────────────────────────────────
                    Rectangle {
                        id: tabBar

                        width: parent.width
                        height: 38
                        radius: 12
                        color: Theme.alpha(Theme.fg, 0.035)
                        border.width: 1
                        border.color: Theme.line

                        readonly property real tabWidth: (width - 8) / 2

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

                        Repeater {
                            model: [
                                { id: "color", label: "Color", icon: "󰏘" },
                                { id: "appearance", label: "Appearance", icon: "󰀻" }
                            ]

                            delegate: Item {
                                required property var modelData
                                required property int index

                                x: 4 + index * tabBar.tabWidth
                                y: 4
                                width: tabBar.tabWidth
                                height: 30

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        text: modelData.icon
                                        color: root.tab === modelData.id ? Theme.accent : Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: modelData.label
                                        color: root.tab === modelData.id ? Theme.accent : Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: root.tab === modelData.id
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setTab(modelData.id, true)
                                }
                            }
                        }
                    }

                    // sliding pages: Color (0) ←→ Appearance (1)
                    Item {
                        id: pageHost

                        width: parent.width
                        clip: true
                        height: root.tab === "color" ? colorCol.implicitHeight
                            : appearanceCol.implicitHeight

                        Behavior on height {
                            NumberAnimation { duration: Motion.dur(Motion.slow); easing.type: Motion.enter }
                        }

                        Item {
                            id: colorPage

                            width: pageHost.width
                            height: colorCol.implicitHeight
                            x: -root.tabSlide * pageHost.width
                            enabled: root.tab === "color"

                            Column {
                                id: colorCol

                                width: parent.width
                                spacing: 10

                                // ── colours ────────────────────────────
                                RowLayout {
                                    id: coloursAnchor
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
                                    Item { Layout.fillWidth: true }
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
                                            readonly property bool focused: root.focusArea === "colours"
                                                && root.cursor === palTile.index
                                            readonly property bool hot: palTile.focused
                                                || palMouse.containsMouse

                                            width: (paletteGrid.width - 6) / 2
                                            height: 40
                                            radius: 11
                                            color: palTile.hot
                                                ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
                                                : (palTile.active
                                                    ? Theme.alpha(Theme.accent, 0.06)
                                                    : Theme.alpha(Theme.fg, 0.03))
                                            border.width: 1
                                            border.color: palTile.hot
                                                ? Theme.accent
                                                : (palTile.active ? Theme.accentSoft : Theme.line)

                                            Rectangle {
                                                x: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 42
                                                height: 28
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
                                                width: parent.width - 66
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: palTile.item.label
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 11
                                                font.bold: palTile.hot || palTile.active
                                                elide: Text.ElideRight
                                            }

                                            MouseArea {
                                                id: palMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.focusArea = "colours"
                                                    root.cursor = palTile.index
                                                    root.commitPalette(palTile.item)
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── custom palette ─────────────────────
                                Column {
                                    id: customSection
                                    width: parent.width
                                    spacing: 6

                                    RowLayout {
                                        id: customAnchor
                                        width: parent.width
                                        spacing: 8

                                        Text {
                                            text: "CUSTOM"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 1.4
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        spacing: 6

                                        Repeater {
                                            model: root.baseChoices

                                            delegate: Rectangle {
                                                id: baseChip

                                                required property var modelData
                                                required property int index

                                                readonly property bool on: Colorway.id === "custom"
                                                    && Colorway.custom.base === baseChip.modelData.id
                                                readonly property bool focused: root.focusArea === "custom"
                                                    && root.customRow === 0 && root.customCol === baseChip.index
                                                readonly property bool hot: baseChip.focused
                                                    || baseMouse.containsMouse

                                                width: 64
                                                height: 28
                                                radius: 9
                                                color: baseChip.hot
                                                    ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
                                                    : (baseChip.on ? Theme.alpha(Theme.accent, 0.10)
                                                        : Theme.alpha(Theme.fg, 0.03))
                                                border.width: 1
                                                border.color: baseChip.hot ? Theme.accent
                                                    : (baseChip.on ? Theme.accentSoft : Theme.line)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: baseChip.modelData.label
                                                    color: baseChip.hot ? Theme.fg
                                                        : (baseChip.on ? Theme.accent : Theme.fg)
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                    font.bold: baseChip.hot || baseChip.on
                                                }

                                                MouseArea {
                                                    id: baseMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.focusArea = "custom"
                                                        root.customRow = 0
                                                        root.customCol = baseChip.index
                                                        root.commitCustom(baseChip.modelData.id,
                                                            Colorway.custom.accent)
                                                    }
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
                                                required property int index

                                                readonly property bool on: Colorway.id === "custom"
                                                    && String(Colorway.custom.accent).toLowerCase()
                                                    === String(dot.modelData).toLowerCase()
                                                readonly property bool focused: root.focusArea === "custom"
                                                    && root.customRow === 1 && root.customCol === dot.index
                                                readonly property bool hot: dot.focused
                                                    || dotMouse.containsMouse

                                                width: 22
                                                height: 22
                                                radius: 7
                                                color: dot.modelData
                                                border.width: 2
                                                border.color: dot.on ? Theme.fg : Theme.line

                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    radius: 10
                                                    visible: dot.hot
                                                    color: "transparent"
                                                    border.width: 1.5
                                                    border.color: Theme.fg
                                                }

                                                MouseArea {
                                                    id: dotMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.focusArea = "custom"
                                                        root.customRow = 1
                                                        root.customCol = dot.index
                                                        root.commitCustom(Colorway.custom.base,
                                                            dot.modelData)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                AuraSection {
                                    id: auraSection
                                    active: root.tab === "color" && root.open
                                        && root.focusArea === "aura"
                                    onFocusRequested: (id) => {
                                        root.focusArea = "aura"
                                        auraSection.setControl(id)
                                        Qt.callLater(root.ensureFocusVisible)
                                    }
                                }
                            }
                        }

                        Item {
                            id: appearancePage

                            width: pageHost.width
                            height: appearanceCol.implicitHeight
                            x: (1 - root.tabSlide) * pageHost.width
                            enabled: root.tab === "appearance"

                            Column {
                                id: appearanceCol

                                width: parent.width
                                spacing: 10

                                // ── common overlay setting ─────────────
                                RowLayout {
                                    id: overlayAnchor
                                    width: parent.width
                                    spacing: 8
                                    height: 28

                                    Text {
                                        text: "OVERLAY"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.bold: true
                                        font.letterSpacing: 1.4
                                    }
                                    Item { Layout.fillWidth: true }
                                    ToggleChip {
                                        label: "Panel overlay"
                                        on: OverlayPrefs.enabled
                                        focused: root.focusArea === "overlay"
                                        onToggled: {
                                            root.focusArea = "overlay"
                                            OverlayPrefs.toggle()
                                        }
                                    }
                                }

                                // ── bar variants (bar.json) ────────────
                                Rectangle {
                                    id: barAnchor

                                    width: parent.width
                                    height: 1
                                    color: Theme.line
                                }

                                Column {
                                    id: barVariantsSection

                                    width: parent.width
                                    spacing: 6

                                    RowLayout {
                                        width: parent.width
                                        spacing: 8

                                        Text {
                                            text: "BAR VARIANTS"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 1.4
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: BarConfig.activeId || ""
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }

                                    Grid {
                                        id: barVariantGrid

                                        width: parent.width
                                        columns: 2
                                        spacing: 6

                                        Repeater {
                                            model: BarConfig.variantList

                                            delegate: Rectangle {
                                                id: barVarTile

                                                required property var modelData
                                                required property int index

                                                readonly property bool on: barVarTile.modelData.active
                                                readonly property bool focused: root.focusArea === "bar"
                                                    && root.focusIndex === barVarTile.index
                                                readonly property bool hot: barVarTile.focused
                                                    || barVarMouse.containsMouse

                                                width: (barVariantGrid.width - 6) / 2
                                                height: 36
                                                radius: 10
                                                color: barVarTile.hot
                                                    ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
                                                    : (barVarTile.on
                                                        ? Theme.alpha(Theme.accent, 0.08)
                                                        : Theme.alpha(Theme.fg, 0.03))
                                                border.width: 1
                                                border.color: barVarTile.hot ? Theme.accent
                                                    : (barVarTile.on ? Theme.accentSoft : Theme.line)

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 9
                                                    spacing: 6

                                                    Text {
                                                        text: barVarTile.on ? "●" : "○"
                                                        color: barVarTile.on ? Theme.teal : Theme.dim
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: barVarTile.modelData.label
                                                        color: barVarTile.hot ? Theme.fg
                                                            : (barVarTile.on ? Theme.accent : Theme.fg)
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                        font.bold: barVarTile.hot || barVarTile.on
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        visible: barVarTile.on
                                                        text: "✓"
                                                        color: Theme.accent
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                    }
                                                }

                                                MouseArea {
                                                    id: barVarMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.commitLayout("bar",
                                                        barVarTile.modelData.id, barVarTile.index)
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        id: barEditorButton

                                        readonly property bool hot: root.focusArea === "baredit"
                                            || barEditMouse.containsMouse

                                        width: parent.width
                                        height: 34
                                        radius: 10
                                        color: root.focusArea === "baredit"
                                            ? Theme.alpha(Theme.accent, 0.28)
                                            : (barEditorButton.hot
                                                ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
                                                : Theme.alpha(Theme.fg, 0.035))
                                        border.width: 1
                                        border.color: root.focusArea === "baredit"
                                            ? Theme.accent
                                            : (barEditorButton.hot ? Theme.accent : Theme.line)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 6
                                            Text {
                                                text: "󰀻"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: "Edit bar layout…"
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                                font.bold: barEditorButton.hot
                                            }
                                            Text {
                                                text: "drag & drop"
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        MouseArea {
                                            id: barEditMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.editBar()
                                        }
                                    }
                                }

                                // ── active variant style ───────────────
                                Rectangle {
                                    id: barStyleSection

                                    width: parent.width
                                    height: barStyleCol.implicitHeight + 20
                                    radius: 11
                                    color: Theme.alpha(Theme.fg, 0.025)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: barStyleCol

                                        x: 10
                                        y: 10
                                        width: parent.width - 20
                                        spacing: 2

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            spacing: 8
                                            Text {
                                                text: "BAR STYLE"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "applies to “"
                                                    + (BarConfig.variantList.find(v => v.active)
                                                        ? BarConfig.variantList.find(v => v.active).label
                                                        : BarConfig.activeId) + "”"
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        SliderRow {
                                            width: parent.width
                                            label: "Height"
                                            value: Number(BarConfig.activeStyle.height || 42)
                                            valueText: Math.round(value) + " px"
                                            min: 24; max: 96; step: 1
                                            onEdited: (v) => BarConfig.updateActiveStyle("height", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Edge inset"
                                            value: Number(BarConfig.activeStyle.edgeInset || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 120; step: 1
                                            onEdited: (v) => BarConfig.updateActiveStyle("edgeInset", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Item spacing"
                                            value: Number(BarConfig.activeStyle.spacing || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 24; step: 1
                                            onEdited: (v) => BarConfig.updateActiveStyle("spacing", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Section gap"
                                            value: Number(BarConfig.activeStyle.sectionGap || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 32; step: 1
                                            onEdited: (v) => BarConfig.updateActiveStyle("sectionGap", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Panel radius"
                                            value: Number(BarConfig.activeStyle.panelRadius || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 52; step: 1
                                            onEdited: (v) => BarConfig.updateActiveStyle("panelRadius", Math.round(v))
                                        }
                                    }
                                }

                                Rectangle {
                                    id: layoutStart

                                    width: parent.width
                                    height: 1
                                    color: Theme.line
                                }

                                // ── layouts ────────────────────────────
                                Repeater {
                                    model: root.layoutSections

                                    delegate: Column {
                                        id: section

                                        required property var modelData

                                        width: contentColumn.width
                                        spacing: 6

                                        Text {
                                            text: section.modelData.title
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 1.4
                                        }

                                        Row {
                                            width: parent.width
                                            spacing: 8

                                            Repeater {
                                                model: section.modelData.options

                                                delegate: Rectangle {
                                                    id: optTile

                                                    required property var modelData
                                                    required property int index

                                                    readonly property int optCount:
                                                        section.modelData.options.length
                                                    readonly property bool on:
                                                        section.modelData.current === optTile.modelData.id
                                                    readonly property bool focused:
                                                        root.focusArea === section.modelData.key
                                                        && root.focusIndex === optTile.index
                                                    readonly property bool hot:
                                                        optTile.focused || optMouse.containsMouse

                                                    width: (contentColumn.width - 8 * (optTile.optCount - 1))
                                                        / Math.max(1, optTile.optCount)
                                                    height: 34
                                                    radius: 10
                                                    color: optTile.hot
                                                        ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
                                                        : (optTile.on
                                                            ? Theme.alpha(Theme.accent, 0.08)
                                                            : Theme.alpha(Theme.fg, 0.03))
                                                    border.width: 1
                                                    border.color: optTile.hot ? Theme.accent
                                                        : (optTile.on ? Theme.accentSoft : Theme.line)

                                                    Text {
                                                        x: 10
                                                        width: parent.width - 28
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: optTile.modelData.label
                                                        color: optTile.hot ? Theme.fg
                                                            : (optTile.on ? Theme.accent : Theme.fg)
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                        font.bold: optTile.hot || optTile.on
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        anchors.right: parent.right
                                                        anchors.rightMargin: 10
                                                        anchors.verticalCenter: parent.verticalCenter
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
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.commitLayout(
                                                            section.modelData.key,
                                                            optTile.modelData.id,
                                                            optTile.index)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── wallpaper style ────────────────────
                                Column {
                                    id: wallpaperSection

                                    width: parent.width
                                    spacing: 6

                                    RowLayout {
                                        id: wallpaperAnchor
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
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: WallpaperStyle.labelFor(WallpaperStyle.styleId)
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }

                                    Grid {
                                        width: parent.width
                                        columns: 2
                                        spacing: 6

                                        Repeater {
                                            model: WallpaperStyle.styles

                                            delegate: Rectangle {
                                                id: wpTile

                                                required property var modelData
                                                required property int index

                                                readonly property bool on:
                                                    WallpaperStyle.styleId === wpTile.modelData.id
                                                readonly property bool focused:
                                                    root.focusArea === "wallpaper"
                                                    && root.focusIndex === wpTile.index
                                                readonly property bool hot:
                                                    wpTile.focused || wpMouse.containsMouse

                                                width: (contentColumn.width - 6) / 2
                                                height: 34
                                                radius: 10
                                                color: wpTile.hot
                                                    ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
                                                    : (wpTile.on
                                                        ? Theme.alpha(Theme.accent, 0.08)
                                                        : Theme.alpha(Theme.fg, 0.03))
                                                border.width: 1
                                                border.color: wpTile.hot ? Theme.accent
                                                    : (wpTile.on ? Theme.accentSoft : Theme.line)

                                                Text {
                                                    x: 10
                                                    width: parent.width - 28
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: wpTile.modelData.label
                                                    color: wpTile.hot ? Theme.fg
                                                        : (wpTile.on ? Theme.accent : Theme.fg)
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                    font.bold: wpTile.hot || wpTile.on
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    anchors.right: parent.right
                                                    anchors.rightMargin: 10
                                                    anchors.verticalCenter: parent.verticalCenter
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
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.focusArea = "wallpaper"
                                                        root.focusIndex = wpTile.index
                                                        WallpaperStyle.setStyle(wpTile.modelData.id)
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
            }
        }
    }
}
