// ShellMenu.qml — the one control drawer (Super+N / Super+I). It slides in
// from the left and holds both axes of the shell:
//
//   * colours — hovering a palette applies it immediately (live preview)
//   * layouts — click a bar / launcher / power / card mock-up to switch it;
//               everything except the top bar shows a small preview
//
// Changes are saved by Colorway / ShellLayout as they happen.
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
        { key: "bar", title: "TOP BAR", note: "no preview · it is right there",
          options: ShellLayout.barOptions, current: ShellLayout.bar, previews: false },
        { key: "launcher", title: "LAUNCHER", note: "Super+A / Super+Tab",
          options: ShellLayout.launcherOptions, current: ShellLayout.launcher, previews: true },
        { key: "power", title: "POWER MENU", note: "Ctrl+Alt+Delete",
          options: ShellLayout.powerOptions, current: ShellLayout.power, previews: true },
        { key: "menu", title: "CLIPBOARD · KEYBINDS", note: "Super+V / Super+/",
          options: ShellLayout.menuOptions, current: ShellLayout.menu, previews: true }
    ]

    function isPaletteActive(it) {
        return it.id === "custom" ? Colorway.id === "custom" : Colorway.id === it.id
    }

    function previewPalette(it) {
        paletteTimer.item = it
        paletteTimer.restart()
    }

    function applyPalette(it) {
        if (!it) return
        if (it.id === "custom") {
            if (Colorway.id !== "custom")
                Colorway.applyCustom(Colorway.custom.base, Colorway.custom.accent)
        } else if (Colorway.id !== it.id) {
            Colorway.applyId(it.id)
        }
    }

    function previewCustom(base, accent) {
        customTimer.base = base
        customTimer.accent = accent
        customTimer.restart()
    }

    function applyCustom(base, accent) {
        if (base === Colorway.custom.base && accent === Colorway.custom.accent
                && Colorway.id === "custom") return
        Colorway.applyCustom(base, accent)
    }

    function pickLayout(key, id) {
        ShellLayout.setPart(key, id)
    }

    function show(section) {
        root.scrollTarget = section || "colours"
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

    // hover delays: a colour is applied after the pointer rests on it briefly
    Timer {
        id: paletteTimer
        interval: 90
        property var item: null
        onTriggered: root.applyPalette(item)
    }

    Timer {
        id: customTimer
        interval: 90
        property string base: ""
        property string accent: ""
        onTriggered: root.applyCustom(base, accent)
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
        Shortcut { sequence: "1"; onActivated: root.applyPalette(root.paletteItems[0]) }
        Shortcut { sequence: "2"; onActivated: root.applyPalette(root.paletteItems[1]) }
        Shortcut { sequence: "3"; onActivated: root.applyPalette(root.paletteItems[2]) }
        Shortcut { sequence: "4"; onActivated: root.applyPalette(root.paletteItems[3]) }
        Shortcut { sequence: "5"; onActivated: root.applyPalette(root.paletteItems[4]) }
        Shortcut { sequence: "6"; onActivated: root.applyPalette(root.paletteItems[5]) }
        Shortcut { sequence: "7"; onActivated: root.applyPalette(root.paletteItems[6]) }
        Shortcut { sequence: "8"; onActivated: root.applyPalette(root.paletteItems[7]) }
        Shortcut { sequence: "9"; onActivated: root.applyPalette(root.paletteItems[8]) }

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
                            text: "hover colours · click layouts"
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
                            text: "applies on hover"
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

                                width: (paletteGrid.width - 6) / 2
                                height: 46
                                radius: 11
                                color: palMouse.containsMouse || palTile.active
                                    ? Theme.alpha(Theme.accent, 0.13)
                                    : Theme.alpha(Theme.fg, 0.035)
                                border.width: 1
                                border.color: palTile.active
                                    ? Theme.accent
                                    : (palMouse.containsMouse ? Theme.accentSoft : Theme.line)

                                Behavior on color { ColorAnimation { duration: 110 } }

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
                                    font.bold: palTile.active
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

                                    onEntered: root.previewPalette(palTile.item)
                                    onExited: if (paletteTimer.item === palTile.item) paletteTimer.stop()
                                    onClicked: {
                                        paletteTimer.stop()
                                        root.applyPalette(palTile.item)
                                    }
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
                                    onExited: customTimer.stop()
                                    onClicked: {
                                        customTimer.stop()
                                        root.applyCustom(baseChip.modelData.id, Colorway.custom.accent)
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
                                    onExited: customTimer.stop()
                                    onClicked: {
                                        customTimer.stop()
                                        root.applyCustom(Colorway.custom.base, dot.modelData)
                                    }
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

                            // top bar: plain chips (no previews)
                            Row {
                                visible: !section.modelData.previews
                                width: parent.width
                                spacing: 8

                                Repeater {
                                    model: section.modelData.options

                                    delegate: Rectangle {
                                        id: barChip

                                        required property var modelData

                                        readonly property bool on: section.modelData.current === barChip.modelData.id

                                        width: (contentColumn.width - 16) / 3
                                        height: 42
                                        radius: 11
                                        color: barChip.on
                                            ? Theme.alpha(Theme.accent, 0.16)
                                            : (barHover.hovered
                                                ? Theme.alpha(Theme.accent, 0.09)
                                                : Theme.alpha(Theme.fg, 0.035))
                                        border.width: 1
                                        border.color: barChip.on ? Theme.accent : Theme.line

                                        HoverHandler { id: barHover }

                                        Text {
                                            anchors.centerIn: parent
                                            text: barChip.modelData.label
                                            color: barChip.on ? Theme.accent : Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: barChip.on
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.pickLayout(section.modelData.key, barChip.modelData.id)
                                        }
                                    }
                                }
                            }

                            // launcher / power / menu: live mock-ups
                            Row {
                                visible: section.modelData.previews
                                width: parent.width
                                spacing: 8

                                Repeater {
                                    model: section.modelData.options

                                    delegate: Rectangle {
                                        id: optTile

                                        required property var modelData

                                        readonly property bool on: section.modelData.current === optTile.modelData.id
                                        readonly property string pvKind: section.modelData.key + ":" + optTile.modelData.id

                                        width: (contentColumn.width - 16) / 3
                                        height: 100
                                        radius: 12
                                        color: optTile.on
                                            ? Theme.alpha(Theme.accent, 0.14)
                                            : (optMouse.containsMouse
                                                ? Theme.alpha(Theme.accent, 0.08)
                                                : Theme.alpha(Theme.fg, 0.03))
                                        border.width: 1
                                        border.color: optTile.on ? Theme.accent : Theme.line

                                        Behavior on color { ColorAnimation { duration: 110 } }

                                        LayoutPreview {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 7
                                            kind: optTile.pvKind
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 76
                                            width: parent.width - 10
                                            horizontalAlignment: Text.AlignHCenter
                                            text: optTile.modelData.label
                                            color: optTile.on ? Theme.accent : Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: optTile.on
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            x: parent.width - 16
                                            y: 5
                                            visible: optTile.on
                                            text: "✓"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: optMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.pickLayout(section.modelData.key, optTile.modelData.id)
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
