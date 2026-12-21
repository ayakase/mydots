// LayoutMenu.qml — layout picker (Super+I). Slides in from the left and lets
// you choose the bar, launcher, power menu and clipboard/keys card shape
// independently. Colours are not touched here; the palette has its own menu.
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

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    readonly property var sections: [
        { key: "bar", title: "TOP BAR", note: "always on screen", options: ShellLayout.barOptions, current: ShellLayout.bar },
        { key: "launcher", title: "LAUNCHER", note: "Super+A / Super+Tab", options: ShellLayout.launcherOptions, current: ShellLayout.launcher },
        { key: "power", title: "POWER MENU", note: "Ctrl+Alt+Delete", options: ShellLayout.powerOptions, current: ShellLayout.power },
        { key: "menu", title: "CLIPBOARD · KEYBINDS", note: "Super+V / Super+/", options: ShellLayout.menuOptions, current: ShellLayout.menu }
    ]

    readonly property var rows: {
        const out = []
        for (let s = 0; s < root.sections.length; ++s) {
            const sec = root.sections[s]
            out.push({ kind: "head", key: sec.key, title: sec.title, note: sec.note })
            for (let i = 0; i < sec.options.length; ++i) {
                const o = sec.options[i]
                out.push({ kind: "opt", key: sec.key, id: o.id, label: o.label, desc: o.desc,
                           current: sec.current })
            }
        }
        return out
    }

    function indexOfOption(key, id) {
        for (let i = 0; i < root.rows.length; ++i) {
            const row = root.rows[i]
            if (row.kind === "opt" && row.key === key && row.id === id) return i
        }
        return root.firstOption()
    }

    function show() {
        root.selected = root.indexOfOption("bar", ShellLayout.bar)
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        root.hoverReady = false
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

    function firstOption() {
        for (let i = 0; i < root.rows.length; ++i)
            if (root.rows[i].kind === "opt") return i
        return 0
    }

    function move(delta) {
        const n = root.rows.length
        if (n === 0) return
        let i = root.selected
        for (let step = 0; step < n; ++step) {
            i = (i + delta + n) % n
            if (root.rows[i].kind === "opt") {
                root.selected = i
                return
            }
        }
    }

    function activate() {
        const row = root.rows[root.selected]
        if (!row || row.kind !== "opt") return
        ShellLayout.setPart(row.key, row.id)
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
        id: hoverTimer
        interval: 160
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
        WlrLayershell.namespace: "quickshell-layout"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Up"; onActivated: root.move(-1) }
        Shortcut { sequence: "Left"; onActivated: root.move(-1) }
        Shortcut { sequence: "Down"; onActivated: root.move(1) }
        Shortcut { sequence: "Right"; onActivated: root.move(1) }
        Shortcut { sequence: "Escape"; onActivated: root.dismiss() }
        Shortcut { sequence: "Return"; onActivated: root.activate() }
        Shortcut { sequence: "Enter"; onActivated: root.activate() }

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

            width: 368
            height: Math.min(parent.height - 24, body.implicitHeight + 36)
            y: 12
            x: root.panelIn ? 12 : -(width + 32)
            radius: 22
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.solid(Theme.cardTop) }
                GradientStop { position: 1.0; color: Theme.solid(Theme.cardBottom) }
            }

            opacity: root.panelIn ? 1 : 0.4

            Behavior on x {
                NumberAnimation { duration: root.panelIn ? 260 : 200; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 200 : 150; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            // sheen rounded to the card silhouette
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

            Column {
                id: body

                x: 18
                y: 18
                width: card.width - 36
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "󰕮"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 15
                    }
                    Text {
                        text: "Layout"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 15
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "mix and match"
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

                Repeater {
                    model: root.rows

                    delegate: Item {
                        id: rowItem

                        required property var modelData
                        required property int index

                        readonly property bool head: rowItem.modelData.kind === "head"
                        readonly property bool on: !rowItem.head && rowItem.modelData.current === rowItem.modelData.id
                        readonly property bool sel: !rowItem.head && rowItem.index === root.selected

                        width: body.width
                        height: rowItem.head ? (rowItem.index === 0 ? 24 : 34) : 44

                        RowLayout {
                            visible: rowItem.head
                            width: parent.width
                            height: parent.height
                            spacing: 8

                            Text {
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 6
                                text: rowItem.head ? rowItem.modelData.title : ""
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 1.4
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 6
                                horizontalAlignment: Text.AlignRight
                                text: rowItem.head ? rowItem.modelData.note : ""
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                        }

                        Rectangle {
                            visible: !rowItem.head
                            anchors.fill: parent
                            radius: 11
                            color: rowItem.sel
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                : (rowHover.hovered
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09)
                                    : "transparent")
                            border.width: rowItem.sel ? 1 : 0
                            border.color: Theme.accentSoft

                            Behavior on color { ColorAnimation { duration: 110 } }
                        }

                        HoverHandler {
                            id: rowHover
                            enabled: !rowItem.head
                            onHoveredChanged: {
                                if (hovered && root.hoverReady) root.selected = rowItem.index
                            }
                        }

                        Rectangle {
                            visible: !rowItem.head
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            radius: 4
                            color: rowItem.on ? Theme.accent : Theme.line
                            border.width: rowItem.on ? 0 : 1
                            border.color: Theme.dim
                        }

                        Text {
                            visible: !rowItem.head
                            x: 26
                            y: 5
                            text: rowItem.head ? "" : rowItem.modelData.label
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 12
                            font.bold: rowItem.on
                        }

                        Text {
                            visible: !rowItem.head
                            x: 26
                            y: 22
                            width: parent.width - 40
                            text: rowItem.head ? "" : rowItem.modelData.desc
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: !rowItem.head && rowItem.on
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "✓"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 12
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !rowItem.head
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selected = rowItem.index
                                root.activate()
                            }
                        }
                    }
                }

                Item { width: 1; height: 4 }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.line
                }

                // current mix
                Text {
                    width: parent.width
                    text: ShellLayout.describe()
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    width: parent.width
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "layout only · colours live in the palette menu"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                        wrapMode: Text.Wrap
                    }
                    Text {
                        text: "Super+N"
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
