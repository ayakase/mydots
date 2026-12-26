import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"
import "."

// QuickPanel.qml — volume, microphone, backlight and updates in one place.
Item {
    id: root

    property real vol: 0
    property bool volMuted: false
    property real mic: 0
    property bool micMuted: false
    property int backlight: 0
    property string updatesLabel: ""

    function run(cmd) {
        action.command = ["sh", "-c", cmd]
        action.running = true
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Process { id: action; command: [] }
    Process { id: updater; command: ["kitty", "-e", "yay", "-Syu"] }
    Process {
        id: keys
        command: ["qs", "-c", "mydots", "ipc", "call", "keys", "open"]
    }

    Column {
        id: body
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            icon: "󰒓"
            title: "Quick settings"
            sub: "audio · light · updates"
            meta: root.updatesLabel
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // volume -------------------------------------------------------
        Column {
            width: parent.width
            spacing: 5

            RowLayout {
                width: parent.width
                spacing: 6

                Text {
                    text: root.volMuted ? "󰝟" : (root.vol >= 0.5 ? "󰕾" : "󰖀")
                    color: root.volMuted ? Theme.muted : Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 13
                }
                Text {
                    text: "Volume"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.volMuted ? "muted" : Math.round(root.vol * 100) + "%"
                    color: root.volMuted ? Theme.muted : Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            RowLayout {
                width: parent.width
                spacing: 6

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-")
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: Theme.chip
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.vol))
                        height: parent.height
                        radius: 3
                        color: root.volMuted ? Theme.muted : Theme.accent
                    }
                }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+")
                    }
                }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: root.volMuted ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.25)
                                         : Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "󰝟"
                        color: root.volMuted ? Theme.red : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
                    }
                }
            }
        }

        // microphone ---------------------------------------------------
        Column {
            width: parent.width
            spacing: 5

            RowLayout {
                width: parent.width
                spacing: 6

                Text {
                    text: root.micMuted ? "󰍭" : "󰍬"
                    color: root.micMuted ? Theme.muted : Theme.teal
                    font.family: Theme.font
                    font.pixelSize: 13
                }
                Text {
                    text: "Microphone"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.micMuted ? "muted" : Math.round(root.mic * 100) + "%"
                    color: root.micMuted ? Theme.muted : Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            RowLayout {
                width: parent.width
                spacing: 6

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%-")
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: Theme.chip
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.mic))
                        height: parent.height
                        radius: 3
                        color: root.micMuted ? Theme.muted : Theme.teal
                    }
                }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%+")
                    }
                }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: root.micMuted ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.25)
                                         : Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "󰍭"
                        color: root.micMuted ? Theme.red : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")
                    }
                }
            }
        }

        // backlight ----------------------------------------------------
        Column {
            width: parent.width
            spacing: 5

            RowLayout {
                width: parent.width
                spacing: 6

                Text {
                    text: "󰃠"
                    color: Theme.yellow
                    font.family: Theme.font
                    font.pixelSize: 13
                }
                Text {
                    text: "Brightness"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.backlight + "%"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            RowLayout {
                width: parent.width
                spacing: 6

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("brightnessctl set 5%-")
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: Theme.chip
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.backlight / 100))
                        height: parent.height
                        radius: 3
                        color: Theme.yellow
                    }
                }

                Rectangle {
                    width: 24
                    height: 24
                    radius: 7
                    color: Theme.chip
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("brightnessctl set 5%+")
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // footer -------------------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: 9
                color: updateHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Theme.chip

                HoverHandler { id: updateHover }

                Text {
                    anchors.centerIn: parent
                    text: "󰚰  update system"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 10
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: updater.running = true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: 9
                color: keyHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : Theme.chip

                HoverHandler { id: keyHover }

                Text {
                    anchors.centerIn: parent
                    text: "󰌌  keybinds"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 10
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: keys.running = true
                }
            }
        }
    }
}
