// layouts/power/orb/PowerMenu.qml — session menu: glass card
// with a row of circular aqua orbs.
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
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                    root.move(-1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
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

            width: 690
            height: body.implicitHeight + 40
            anchors.centerIn: parent
            radius: 28
            clip: true
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.cardTop, 0.85)

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
                GradientStop { position: 0.6; color: Theme.mix(Theme.cardTop, Theme.accent, 0.12) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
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

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: parent.radius - 1
                opacity: 0.75
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.90) }
                    GradientStop { position: Math.min(1.0, 96 / Math.max(1, panel.height - 2)); color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                }
            }

            ColumnLayout {
                id: body

                anchors.fill: parent
                anchors.margins: 20
                spacing: 10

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
                        text: "·"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "choose what to do"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        text: "← →  ·  ↵  ·  esc"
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

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: root.items

                        delegate: Item {
                            id: orbItem

                            required property var modelData
                            required property int index

                            readonly property bool sel: orbItem.index === root.selected
                            readonly property color tint: orbItem.modelData.colour

                            Layout.fillWidth: true
                            implicitHeight: 156

                            HoverHandler {
                                id: orbHover
                                onHoveredChanged: {
                                    if (hovered) root.selected = orbItem.index
                                }
                            }

                            Rectangle {
                                id: orb

                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 6
                                width: 86
                                height: 86
                                radius: 43
                                color: Theme.alpha(Theme.cardTop, 0.72)
                                border.width: orbItem.sel ? 2.5 : 1
                                border.color: orbItem.sel ? orbItem.tint : Theme.alpha(Theme.cardTop, 0.92)
                                scale: orbItem.sel ? 1.10 : 1

                                Behavior on scale {
                                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                }

                                // glossy bubble cap (matches the orb silhouette)
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: parent.radius - 1
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.55) }
                                        GradientStop { position: 0.48; color: Qt.rgba(1, 1, 1, 0) }
                                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                                    }
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 60
                                    height: 60
                                    radius: 30
                                    color: Qt.rgba(orbItem.tint.r, orbItem.tint.g, orbItem.tint.b, orbItem.sel ? 0.22 : 0.12)

                                    Text {
                                        anchors.centerIn: parent
                                        text: orbItem.modelData.glyph
                                        color: orbItem.tint
                                        font.family: Theme.font
                                        font.pixelSize: 30
                                    }
                                }
                            }

                            Text {
                                y: 104
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: orbItem.modelData.label
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: orbItem.sel
                            }

                            Text {
                                y: 126
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: orbItem.modelData.hint
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 10
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selected = orbItem.index
                                    root.fire(orbItem.index)
                                }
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
