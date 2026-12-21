// ThemeMenu.qml — shared theme picker. Fullscreen dim fades in first, then a
// card lists the available themes with a small palette preview. Arrows move,
// Enter/click applies, Esc closes; the theme is applied after the card is gone
// so the close animation plays in the old palette without a colour jump.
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
    property bool hoverReady: false
    property int selected: 0
    property string pending: ""

    readonly property var entries: [
        {
            name: "scifi",
            label: "Sci-Fi",
            desc: "dark pill islands · morph panels · radial dial",
            bg: "#16161e", accent: "#c6a0f6", fg: "#cdd6f4"
        },
        {
            name: "aero",
            label: "Frutiger Aero",
            desc: "glossy glass bar · dropdowns · grid start menu",
            bg: "#eaf7fd", accent: "#009fdb", fg: "#0b3550"
        },
        {
            name: "sakura",
            label: "Sakura",
            desc: "pink pods + notch · petals · list launcher",
            bg: "#fff6f8", accent: "#e86a92", fg: "#4a2a38"
        }
    ]

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function show() {
        root.selected = Math.max(0, root.entries.findIndex(e => e.name === ActiveTheme.name))
        root.pending = ""
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        root.hoverReady = false
        applyTimer.stop()
        panelTimer.restart()
        hoverTimer.restart()
    }

    function dismiss() {
        if (!root.open && !root.closing) return
        root.closing = true
        root.open = false
        root.panelIn = false
        overlayOutTimer.restart()
        closeTimer.restart()
    }

    function toggle() {
        if (root.open) root.dismiss()
        else root.show()
    }

    function move(delta) {
        const n = root.entries.length
        root.selected = (root.selected + delta + n) % n
    }

    function apply(i) {
        const e = root.entries[i]
        if (!e) return
        root.selected = i
        if (e.name === ActiveTheme.name) {
            root.dismiss()
            return
        }
        root.pending = e.name
        root.dismiss()
        applyTimer.restart()
    }

    Timer {
        id: panelTimer
        interval: 120
        onTriggered: if (root.open) root.panelIn = true
    }

    Timer {
        id: overlayOutTimer
        interval: 100
        onTriggered: if (!root.open) root.overlayIn = false
    }

    Timer {
        id: closeTimer
        interval: 260
        onTriggered: root.closing = false
    }

    Timer {
        id: applyTimer
        interval: 275
        onTriggered: {
            const next = root.pending
            root.pending = ""
            if (next !== "") ActiveTheme.set(next)
        }
    }

    Timer {
        id: hoverTimer
        interval: 180
        onTriggered: root.hoverReady = true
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
        WlrLayershell.namespace: "quickshell-theme"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Up"; onActivated: root.move(-1) }
        Shortcut { sequence: "Left"; onActivated: root.move(-1) }
        Shortcut { sequence: "Down"; onActivated: root.move(1) }
        Shortcut { sequence: "Right"; onActivated: root.move(1) }
        Shortcut { sequence: "Escape"; onActivated: root.dismiss() }
        Shortcut { sequence: "Return"; onActivated: root.apply(root.selected) }
        Shortcut { sequence: "Enter"; onActivated: root.apply(root.selected) }
        Shortcut { sequence: "1"; onActivated: root.apply(0) }
        Shortcut { sequence: "2"; onActivated: root.apply(1) }
        Shortcut { sequence: "3"; onActivated: root.apply(2) }

        // fullscreen dim: fades in first, never scales with the card
        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: root.overlayIn ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: card

            width: 500
            height: content.implicitHeight + 36
            anchors.centerIn: parent
            radius: 24
            clip: true
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.cardTop }
                GradientStop { position: 1.0; color: Theme.cardBottom }
            }

            opacity: root.panelIn ? 1 : 0
            scale: root.panelIn ? 1 : 0.94

            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 190 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.panelIn ? 220 : 130; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            Column {
                id: content

                x: 20
                y: 18
                width: card.width - 40
                spacing: 12

                RowLayout {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "󰏘"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 15
                    }
                    Text {
                        text: "Theme"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 15
                        font.bold: true
                    }
                    Text {
                        text: "·"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "choose a shell theme"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        text: "↑↓ · ↵ · esc"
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

                Column {
                    id: rows
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: root.entries

                        delegate: Rectangle {
                            id: row

                            required property var modelData
                            required property int index

                            readonly property bool sel: row.index === root.selected
                            readonly property bool activeTheme: row.modelData.name === ActiveTheme.name

                            width: rows.width
                            height: 74
                            radius: 16
                            color: row.sel
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                : (rowHover.hovered
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09)
                                    : "transparent")
                            border.width: row.sel ? 1 : 0
                            border.color: Theme.accentSoft

                            Behavior on color { ColorAnimation { duration: 120 } }

                            HoverHandler {
                                id: rowHover
                                onHoveredChanged: {
                                    if (hovered && root.hoverReady) root.selected = row.index
                                }
                            }

                            // palette preview chip
                            Rectangle {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 52
                                height: 42
                                radius: 12
                                color: row.modelData.bg
                                border.width: 1
                                border.color: Theme.line

                                Rectangle {
                                    x: 7
                                    y: 8
                                    width: 20
                                    height: 6
                                    radius: 3
                                    color: row.modelData.accent
                                }
                                Rectangle {
                                    x: 9
                                    y: 19
                                    width: 14
                                    height: 4
                                    radius: 2
                                    color: row.modelData.fg
                                    opacity: 0.65
                                }
                                Rectangle {
                                    x: 30
                                    y: 26
                                    width: 14
                                    height: 8
                                    radius: 4
                                    color: row.modelData.accent
                                    opacity: 0.45
                                }
                            }

                            Text {
                                x: 78
                                y: 14
                                text: row.modelData.label
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: row.sel
                            }

                            Text {
                                x: 78
                                y: 36
                                width: parent.width - 78 - (badge.visible ? badge.width + 20 : 52)
                                text: row.modelData.desc
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            // active badge
                            Rectangle {
                                id: badge

                                visible: row.activeTheme
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: activeLabel.implicitWidth + 16
                                height: 22
                                radius: 11
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

                                Text {
                                    id: activeLabel
                                    anchors.centerIn: parent
                                    text: "active"
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            // keyboard selection chevron (when not the active row)
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.sel && !row.activeTheme
                                text: "›"
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 20
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.apply(row.index)
                            }
                        }
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "applies after the menu closes · 1–3 quick pick"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                    Text {
                        text: ActiveTheme.name
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }
        }
    }
}
