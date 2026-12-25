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

    property bool hosted: true
    property bool previewOn: false
    property int selected: 0

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()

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
        life.show()
        if (!root.previewOn) keyRoot.forceActiveFocus()
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        root.previewOn = false
        life.hide()
    }

    function move(delta) {
        const n = root.items.length
        root.selected = (root.selected + delta + n) % n
    }

    function fire(i) {
        if (root.previewOn || !life.open) return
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


    Process { id: action; command: [] }
    Process {
        id: lockProc
        command: ["qs", "-c", "mydots", "ipc", "call", "lock", "activate"]
    }

    SurfaceState {
        id: life
        openDuration: Motion.card
        closeDuration: Motion.fast
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: root.surfaceIdle()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (Preview.active && Preview.kind === "power") root.show(true)
        else if (life.shown) root.show(false)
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
        WlrLayershell.layer: (root.previewOn || life.closing) ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-power"
        WlrLayershell.keyboardFocus: life.open && !root.previewOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // no scrim: the wallpaper stays visible around the glass card
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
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
            x: panel.x - 10
            y: panel.y + 10
            width: panel.width + 20
            height: panel.height + 20
            radius: panel.radius + 10
            color: "#22000000"
            opacity: life.progress
        }
        Rectangle {
            x: panel.x - 4
            y: panel.y + 5
            width: panel.width + 8
            height: panel.height + 10
            radius: panel.radius + 5
            color: "#3a000000"
            opacity: life.progress
        }

        Rectangle {
            id: panel

            width: 690
            height: body.implicitHeight + 40
            anchors.centerIn: parent
            radius: 28
            clip: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.95) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.bg, 0.90) }
            }
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.38)



            opacity: life.progress
            scale: 0.94 + 0.06 * life.progress

            MouseArea { anchors.fill: parent }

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
                                color: Theme.alpha(Theme.bg, 0.55)
                                border.width: orbItem.sel ? 2.5 : 1
                                border.color: orbItem.sel ? orbItem.tint : Theme.alpha(Theme.fg, 0.18)
                                scale: orbItem.sel ? 1.10 : 1

                                Behavior on scale {
                                    NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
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
            if (!root.hosted) return
            if (Preview.active && Preview.kind === "power")
                root.show(true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

    Component.onCompleted: {
        if (root.hosted && Preview.active && Preview.kind === "power")
            root.show(true)
    }

}
