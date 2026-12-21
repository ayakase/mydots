// layouts/power/list/PowerMenu.qml — session menu: a soft vertical list of
// session actions with a petal marker.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."
import "../../../core"

Scope {
    id: root

    property bool open: false
    property bool previewOn: false
    property bool closing: false
    property bool overlayIn: false
    property bool panelIn: false
    property int selected: 0

    readonly property var items: [
        { glyph: "󰌾", label: "Lock",      hint: "1", action: "lock",     colour: Theme.teal },
        { glyph: "󰍃", label: "Log out",   hint: "2", action: "logout",   colour: Theme.accent },
        { glyph: "󰒲", label: "Suspend",   hint: "3", action: "suspend",  colour: Theme.yellow },
        { glyph: "󰜉", label: "Reboot",    hint: "4", action: "reboot",   colour: Theme.mix(Theme.red, Theme.yellow, 0.45) },
        { glyph: "󰐥", label: "Shut down", hint: "5", action: "poweroff", colour: Theme.red }
    ]

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function show(preview) {
        root.previewOn = !!preview
        root.selected = 0
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        if (!root.previewOn) keyRoot.forceActiveFocus()
        panelTimer.restart()
    }

    function dismiss() {
        if (!root.open && !root.closing) return
        root.closing = true
        root.previewOn = false
        root.open = false
        root.panelIn = false
        overlayOutTimer.restart()
        closeTimer.restart()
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

    function move(delta) {
        const n = root.items.length
        root.selected = (root.selected + delta + n) % n
    }

    function fire(i) {
        if (root.previewOn) return
        const item = root.items[i]
        if (!item) return
        root.dismiss()
        if (item.action === "lock") {
            lockProc.running = true
            return
        }
        if (item.action === "logout") action.command = ["hyprctl", "dispatch", "exit"]
        else if (item.action === "suspend") action.command = ["systemctl", "suspend"]
        else if (item.action === "reboot") action.command = ["systemctl", "reboot"]
        else if (item.action === "poweroff") action.command = ["systemctl", "poweroff"]
        action.running = true
    }

    IpcHandler {
        target: "power"
        function toggle() { root.open ? root.dismiss() : root.show() }
        function menu() { root.show() }
        function dismiss() { root.dismiss() }
        function state(): string {
            return JSON.stringify({ open: root.open, selected: root.selected })
        }
    }

    Process { id: action; command: [] }
    Process {
        id: lockProc
        command: ["qs", "-c", "mydots", "ipc", "call", "lock", "activate"]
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
        WlrLayershell.layer: (root.previewOn || root.closing) ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-power"
        WlrLayershell.keyboardFocus: root.open && !root.previewOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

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

        Item {
            id: keyRoot
            anchors.fill: parent
            focus: true

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
                    root.move(-1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
                    root.move(1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.fire(root.selected)
                    event.accepted = true
                } else if (event.key === Qt.Key_Escape) {
                    root.dismiss()
                    event.accepted = true
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
                    root.selected = event.key - Qt.Key_1
                    root.fire(root.selected)
                    event.accepted = true
                }
            }
        }

        Rectangle {
            id: panel

            width: 360
            height: body.implicitHeight + 36
            anchors.centerIn: parent
            radius: 24
            clip: true
            color: Theme.bg
            border.width: 1
            border.color: Theme.accentSoft

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
            }

            opacity: root.panelIn ? 1 : 0
            scale: root.panelIn ? 1 : 0.94
            y: (parent.height - height) / 2 + (root.panelIn ? 0 : 12)

            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 190 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.panelIn ? 240 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: root.panelIn ? 240 : 130; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: body

                anchors.fill: parent
                anchors.margins: 18
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰐥"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 14
                    }
                    Text {
                        text: "Session"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "choose what to do"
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
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                Repeater {
                    model: root.items

                    delegate: Rectangle {
                        id: row

                        required property var modelData
                        required property int index

                        readonly property bool sel: row.index === root.selected
                        readonly property color tint: row.modelData.colour

                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: 14
                        color: row.sel
                            ? Theme.chip
                            : (rowHover.hovered ? Theme.alpha(Theme.accent, 0.08) : "transparent")
                        border.width: row.sel ? 1 : 0
                        border.color: Theme.accentSoft

                        Behavior on color { ColorAnimation { duration: 120 } }

                        HoverHandler {
                            id: rowHover
                            onHoveredChanged: {
                                if (hovered) root.selected = row.index
                            }
                        }

                        Rectangle {
                            visible: row.sel
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.accent
                        }

                        Rectangle {
                            x: 22
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            radius: 15
                            color: Qt.rgba(row.tint.r, row.tint.g, row.tint.b, row.sel ? 0.20 : 0.10)

                            Text {
                                anchors.centerIn: parent
                                text: row.modelData.glyph
                                color: row.tint
                                font.family: Theme.font
                                font.pixelSize: 17
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 64
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.label
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 13
                            font.bold: row.sel
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.hint
                            color: row.sel ? Theme.accent : Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.bold: row.sel
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selected = row.index
                                root.fire(row.index)
                            }
                        }
                    }
                }
            }
        }
    }
    Connections {
        target: Preview
        function onChanged() {
            if (Preview.active && Preview.kind === "power")
                root.show(true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

    Component.onCompleted: {
        if (Preview.active && Preview.kind === "power")
            root.show(true)
    }

}
