// ShellMenu.qml — the one control drawer (Super+U). It slides in from the
// left and holds both axes of the shell:
//
//   * colours — resting on a preset (or arrow-keying) previews it; the pointer
//               leaving (or Esc) restores the committed one. Click / Enter
//               commits. Window borders + kitty follow the commit.
//   * layouts — resting on an option shows the real launcher / power menu /
//               card preview, leaving puts the committed one back, clicking
//               commits. Hover previews wait for a pointer dwell so sweeping
//               across tiles never flickers between states.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property string scrollTarget: "colours"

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
        onClosed: {
            root.clearColorHover()
            root.clearLayoutPreviews()
            Colorway.reapply()
            root.cursor = root.committedIndex()
        }
    }

    // palette cursor: hover or arrow keys move it and preview that palette
    property int cursor: -1
    property bool keyboardNav: false
    property string pendingPreview: ""
    property string shownPreview: ""
    // pointer-rest preview for colours (same dwell/grace as layout previews)
    property string pendingColorKey: ""
    property var pendingColorTarget: null
    property string shownColorKey: ""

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
        { key: "power", title: "POWER MENU", note: "Ctrl+Alt+Delete", options: ShellLayout.powerOptions, current: ShellLayout.power },
        { key: "menu", title: "CLIPBOARD · KEYBINDS", note: "Super+V / Super+/", options: ShellLayout.menuOptions, current: ShellLayout.menu }
    ]

    function isPaletteActive(it) {
        return it.id === "custom" ? Colorway.id === "custom" : Colorway.id === it.id
    }

    function committedIndex() {
        for (let i = 0; i < root.paletteItems.length; ++i)
            if (root.isPaletteActive(root.paletteItems[i])) return i
        return -1
    }

    function previewPalette(it) {
        if (!it) return
        if (it.kind === "custom") Colorway.previewCustom(Colorway.custom.base, Colorway.custom.accent)
        else Colorway.previewId(it.id)
    }

    function commitPalette(it) {
        if (!it) return
        root.stopColorHover()
        root.shownColorKey = ""
        if (it.kind === "custom") Colorway.applyCustom(Colorway.custom.base, Colorway.custom.accent)
        else Colorway.applyId(it.id)
        root.keyboardNav = false
        root.cursor = root.committedIndex()
    }

    function restorePalette() {
        Colorway.reapply()
        root.cursor = root.committedIndex()
        root.keyboardNav = false
    }

    function stopColorHover() {
        colorPreviewTimer.stop()
        colorClearTimer.stop()
        root.pendingColorKey = ""
        root.pendingColorTarget = null
    }

    function clearColorHover() {
        root.stopColorHover()
        root.shownColorKey = ""
    }

    function applyColorTarget(target) {
        if (!target) return
        if (target.kind === "palette") {
            const it = root.paletteItems[target.index]
            if (it) root.previewPalette(it)
        } else if (target.kind === "base") {
            root.previewCustom(target.base, Colorway.custom.accent)
        } else if (target.kind === "accent") {
            root.previewCustom(Colorway.custom.base, target.accent)
        }
    }

    function hoverColor(key, target) {
        if (!life.open) return
        colorClearTimer.stop()
        root.pendingColorKey = key
        root.pendingColorTarget = target
        colorPreviewTimer.restart()
    }

    function leaveColor(key) {
        if (root.pendingColorKey === key) {
            colorPreviewTimer.stop()
            root.pendingColorKey = ""
            root.pendingColorTarget = null
        }
        if (root.shownColorKey !== "" && !root.keyboardNav && root.pendingColorKey === "")
            colorClearTimer.restart()
    }

    function navigatePalette(delta) {
        const n = root.paletteItems.length
        if (n === 0) return
        root.stopColorHover()
        root.shownColorKey = ""
        root.keyboardNav = true
        let i = root.cursor
        if (i < 0) i = root.committedIndex()
        i = (i + delta + n) % n
        root.cursor = i
        root.previewPalette(root.paletteItems[i])
    }

    // ── custom palette ─────────────────────────────────────────────────
    function previewCustom(base, accent) {
        Colorway.previewCustom(base, accent)
    }

    function commitCustom(base, accent) {
        root.stopColorHover()
        root.shownColorKey = ""
        Colorway.applyCustom(base, accent)
        root.keyboardNav = false
        root.cursor = root.committedIndex()
    }

    // ── layout previews ────────────────────────────────────────────────
    function previewKind(part) {
        if (part === "launcher") return "launcher"
        if (part === "power") return "power"
        if (part === "menu") return "menu"
        return ""
    }

    function previewLayout(part, id) {
        root.pendingPreview = part + ":" + id
        layoutClearTimer.stop()
        layoutPreviewTimer.restart()
    }

    function leaveLayout(part, id) {
        const key = part + ":" + id
        if (root.pendingPreview === key) {
            layoutPreviewTimer.stop()
            root.pendingPreview = ""
        }
        if (!root.keyboardNav)
            layoutClearTimer.restart()
    }

    function commitLayout(part, id) {
        layoutPreviewTimer.stop()
        layoutClearTimer.stop()
        root.pendingPreview = ""
        root.shownPreview = ""
        root.clearColorHover()
        Colorway.reapply()
        Preview.clear()
        ShellLayout.setPart(part, id)
    }

    function clearLayoutPreviews() {
        layoutPreviewTimer.stop()
        layoutClearTimer.stop()
        root.pendingPreview = ""
        root.shownPreview = ""
        Preview.clear()
        ShellLayout.clearAllPreviews()
    }

    function applyScroll() {
        if (!life.open) return
        const y = root.scrollTarget === "layout" ? layoutStart.y - 6 : 0
        const maxY = Math.max(0, flick.contentHeight - flick.height)
        flick.contentY = Math.max(0, Math.min(maxY, y))
    }

    function show(section) {
        root.scrollTarget = section || "colours"
        root.cursor = root.committedIndex()
        root.keyboardNav = false
        root.clearColorHover()
        root.clearLayoutPreviews()
        Colorway.reapply()
        life.show()
        Qt.callLater(root.applyScroll)
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        root.keyboardNav = false
        root.clearColorHover()
        Colorway.reapply()
        root.clearLayoutPreviews()
        life.hide()
    }

    function toggle(section) {
        if (life.open) root.dismiss()
        else root.show(section)
    }

    Timer {
        id: colorPreviewTimer
        interval: Motion.previewDebounce
        onTriggered: {
            const key = root.pendingColorKey
            const target = root.pendingColorTarget
            root.pendingColorKey = ""
            root.pendingColorTarget = null
            if (key === "" || !life.open) return
            root.shownColorKey = key
            root.applyColorTarget(target)
        }
    }

    Timer {
        id: colorClearTimer
        interval: Motion.previewLeave
        onTriggered: {
            if (root.pendingColorKey !== "" || root.keyboardNav || !life.open) return
            if (root.shownColorKey === "") return
            root.shownColorKey = ""
            root.restorePalette()
        }
    }

    Timer {
        id: layoutPreviewTimer
        interval: Motion.previewDebounce
        onTriggered: {
            const key = root.pendingPreview
            if (key === "" || !life.open) return
            root.shownPreview = key
            const parts = key.split(":")
            ShellLayout.previewPart(parts[0], parts[1])
            const kind = root.previewKind(parts[0])
            if (kind !== "") Preview.request(kind, "apps")
        }
    }

    Timer {
        id: layoutClearTimer
        interval: Motion.previewLeave
        onTriggered: {
            if (root.pendingPreview !== "" || !life.open) return
            Preview.clear()
            if (root.shownPreview !== "") {
                ShellLayout.clearPreview(root.shownPreview.split(":")[0])
                root.shownPreview = ""
            }
        }
    }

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
        Shortcut { sequence: "Left"; onActivated: root.navigatePalette(-1) }
        Shortcut { sequence: "Right"; onActivated: root.navigatePalette(1) }
        Shortcut { sequence: "Up"; onActivated: root.navigatePalette(-2) }
        Shortcut { sequence: "Down"; onActivated: root.navigatePalette(2) }
        Shortcut {
            sequence: "Return"
            onActivated: if (root.cursor >= 0) root.commitPalette(root.paletteItems[root.cursor])
        }
        Shortcut {
            sequence: "Enter"
            onActivated: if (root.cursor >= 0) root.commitPalette(root.paletteItems[root.cursor])
        }
        Shortcut { sequence: "1"; onActivated: root.commitPalette(root.paletteItems[0]) }
        Shortcut { sequence: "2"; onActivated: root.commitPalette(root.paletteItems[1]) }
        Shortcut { sequence: "3"; onActivated: root.commitPalette(root.paletteItems[2]) }
        Shortcut { sequence: "4"; onActivated: root.commitPalette(root.paletteItems[3]) }
        Shortcut { sequence: "5"; onActivated: root.commitPalette(root.paletteItems[4]) }
        Shortcut { sequence: "6"; onActivated: root.commitPalette(root.paletteItems[5]) }
        Shortcut { sequence: "7"; onActivated: root.commitPalette(root.paletteItems[6]) }
        Shortcut { sequence: "8"; onActivated: root.commitPalette(root.paletteItems[7]) }
        Shortcut { sequence: "9"; onActivated: root.commitPalette(root.paletteItems[8]) }

        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: 0.7 * life.progress

            MouseArea {
                anchors.fill: parent
                onClicked: if (life.open) root.dismiss()
            }
        }

        Rectangle {
            id: card

            width: root.cardW
            height: Math.min(parent.height - ShellLayout.windowTop - 12,
                contentColumn.implicitHeight + root.pad * 2)
            x: Motion.lerp(-(root.cardW + 32), 12, life.progress)
            y: ShellLayout.windowTop
            radius: 22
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
                        Text {
                            Layout.fillWidth: true
                            text: "rest to preview · click commits"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 11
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
                            text: "↑↓←→ preview · ↵ commit"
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

                                // preview chip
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
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onEntered: {
                                        root.keyboardNav = false
                                        root.cursor = palTile.index
                                        root.hoverColor("pal:" + palTile.index,
                                            { kind: "palette", index: palTile.index })
                                    }
                                    onExited: root.leaveColor("pal:" + palTile.index)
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
                                    : (baseMouse.containsMouse
                                        ? Theme.alpha(Theme.accent, 0.10)
                                        : Theme.alpha(Theme.fg, 0.035))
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
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onEntered: root.hoverColor("base:" + baseChip.modelData.id,
                                        { kind: "base", base: baseChip.modelData.id })
                                    onExited: root.leaveColor("base:" + baseChip.modelData.id)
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
                                scale: dotMouse.containsMouse ? 1.08 : 1

                                Behavior on scale {
                                    NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
                                }

                                MouseArea {
                                    id: dotMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onEntered: root.hoverColor("accent:" + dot.modelData,
                                        { kind: "accent", accent: dot.modelData })
                                    onExited: root.leaveColor("accent:" + dot.modelData)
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
                                            : (optHover.containsMouse
                                                ? Theme.alpha(Theme.accent, 0.08)
                                                : Theme.alpha(Theme.fg, 0.03))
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
                                            id: optHover

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor

                                            onEntered: root.previewLayout(section.modelData.key, optTile.modelData.id)
                                            onExited: root.leaveLayout(section.modelData.key, optTile.modelData.id)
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
                                        : (wpMouse.containsMouse
                                            ? Theme.alpha(Theme.accent, 0.08)
                                            : Theme.alpha(Theme.fg, 0.03))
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
                                        hoverEnabled: true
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
