// PowerMenu.qml — session menu.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    property bool open: false

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function show() {
        root.open = true
    }
    function dismiss() {
        root.open = false
    }

    function run(cmd) {
        root.dismiss()
        action.command = cmd
        action.running = true
    }

    function lockSession() {
        root.dismiss()
        lockProc.running = true
    }

    IpcHandler {
        target: "power"
        function toggle() { root.open ? root.dismiss() : root.show() }
        function menu() { root.show() }
        function dismiss() { root.dismiss() }
    }

    Process {
        id: action
        command: []
    }

    Process {
        id: lockProc
        command: ["qs", "-c", "mydots", "ipc", "call", "lock", "activate"]
    }

    PanelWindow {
        id: win

        visible: root.open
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
        WlrLayershell.namespace: "quickshell-power"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.45)

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: panel

            width: 420
            height: content.implicitHeight + 32
            anchors.centerIn: parent
            radius: 18
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: content

                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                Text {
                    text: "Phiên làm việc"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 12
                    Layout.leftMargin: 4
                }

                Repeater {
                    model: [
                        { glyph: "󰌾", label: "Khoá màn hình", hint: "Super + L", action: "lock" },
                        { glyph: "󰍃", label: "Đăng xuất", hint: "logout", action: "logout" },
                        { glyph: "󰒲", label: "Ngủ", hint: "suspend", action: "suspend" },
                        { glyph: "󰜉", label: "Khởi động lại", hint: "reboot", action: "reboot" },
                        { glyph: "󰐥", label: "Tắt máy", hint: "poweroff", action: "poweroff" }
                    ]

                    delegate: Rectangle {
                        id: item

                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: 12
                        color: hover.hovered ? Theme.chip : "transparent"

                        HoverHandler {
                            id: hover
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Text {
                                text: item.modelData.glyph
                                color: item.modelData.action === "poweroff" ? Theme.red : Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 16
                            }

                            Text {
                                Layout.fillWidth: true
                                text: item.modelData.label
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 14
                            }

                            Text {
                                text: item.modelData.hint
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const a = item.modelData.action
                                if (a === "lock") root.lockSession()
                                else if (a === "logout") root.run(["hyprctl", "dispatch", "exit"])
                                else if (a === "suspend") root.run(["systemctl", "suspend"])
                                else if (a === "reboot") root.run(["systemctl", "reboot"])
                                else if (a === "poweroff") root.run(["systemctl", "poweroff"])
                            }
                        }
                    }
                }
            }
        }
    }
}
