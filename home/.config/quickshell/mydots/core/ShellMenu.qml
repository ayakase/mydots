// ShellMenu.qml — the one control drawer (Super+U). It slides in from the
// left and holds both axes of the shell:
//
//   * colours — hovering / arrow-keying only previews a palette; the pointer
//               leaving (or Esc) restores the committed one. Click / Enter
//               commits. Window borders + kitty follow the commit.
//   * layouts — hovering shows the real bar / launcher / power menu / card,
//               leaving puts the committed one back, clicking commits.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool open: false
    property bool closing: false
    property bool overlayIn: false
    property bool panelIn: false
    property string scrollTarget: "colours"

    // palette cursor: hover or arrow keys move it and preview that palette
    property int cursor: -1
    property bool keyboardNav: false
    property string pendingPreview: ""
    property string shownPreview: ""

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

    function navigatePalette(delta) {
        const n = root.paletteItems.length
        if (n === 0) return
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
        if (root.shownPreview === key)
            layoutClearTimer.restart()
    }

    function commitLayout(part, id) {
        layoutPreviewTimer.stop()
        layoutClearTimer.stop()
        root.pendingPreview = ""
        root.shownPreview = ""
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

    function show(section) {
        root.scrollTarget = section || "colours"
        root.cursor = root.committedIndex()
        root.keyboardNav = false
        Colorway.reapply()
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        panelTimer.restart()
        scrollTimer.restart()
    }

    function dismiss() {
        if (!root.open && !root.closing) return
        root.closing = true
        root.open = false
        root.panelIn = false
        root.keyboardNav = false
        Colorway.reapply()
        root.clearLayoutPreviews()
        overlayOutTimer.restart()
        closeTimer.restart()
    }

    function toggle(section) {
        if (root.open) root.dismiss()
        else root.show(section)
    }

    Timer {
        id: panelTimer
        interval: 90
        onTriggered: if (root.open) root.panelIn = true
    }

    Timer {
        id: overlayOutTimer
        interval: 110
        onTriggered: if (!root.open) root.overlayIn = false
    }

    Timer {
        id: closeTimer
        interval: 280
        onTriggered: root.closing = false
    }

    Timer {
        id: scrollTimer
        interval: 280
        onTriggered: {
            if (!root.open) return
            const y = root.scrollTarget === "layout" ? layoutStart.y - 6 : 0
            flick.contentY = Math.max(0, y)
        }
    }

    Timer {
        id: layoutPreviewTimer
        interval: 130
        onTriggered: {
            const key = root.pendingPreview
            if (key === "") return
            root.shownPreview = key
            const parts = key.split(":")
            ShellLayout.previewPart(parts[0], parts[1])
            const kind = root.previewKind(parts[0])
            if (kind !== "") Preview.request(kind, "apps")
        }
    }

    Timer {
        id: layoutClearTimer
        interval: 110
        onTriggered: {
            if (root.pendingPreview !== "") return
            Preview.clear()
            if (root.shownPreview !== "") {
                ShellLayout.clearPreview(root.shownPreview.split(":")[0])
                root.shownPreview = ""
            }
        }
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
        WlrLayershell.namespace: "quickshell-layout"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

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
            opacity: root.overlayIn ? 0.7 : 0

            Behavior on opacity {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: card

            width: root.cardW
            height: Math.min(parent.height - 24, contentColumn.implicitHeight + root.pad * 2)
            x: root.panelIn ? 12 : -(root.cardW + 32)
            y: 12
            radius: 22
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
            }

            opacity: root.panelIn ? 1 : 0.4

            Behavior on x {
                NumberAnimation { duration: root.panelIn ? 260 : 200; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 200 : 150; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            // sheen, rounded to the card silhouette
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: parent.radius - 1
                opacity: 0.45
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.sheen }
                    GradientStop { position: Math.min(1.0, 110 / Math.max(1, card.height - 2)); color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                }
            }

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
                            text: "hover previews · click commits"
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

                                Behavior on color { ColorAnimation { duration: 100 } }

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
                                        root.previewPalette(palTile.item)
                                    }
                                    onExited: {
                                        if (!root.keyboardNav) root.restorePalette()
                                    }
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

                                    onEntered: root.previewCustom(baseChip.modelData.id, Colorway.custom.accent)
                                    onExited: if (!root.keyboardNav) root.restorePalette()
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
                                    NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                                }

                                MouseArea {
                                    id: dotMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onEntered: root.previewCustom(Colorway.custom.base, dot.modelData)
                                    onExited: if (!root.keyboardNav) root.restorePalette()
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

                                        Behavior on color { ColorAnimation { duration: 100 } }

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
