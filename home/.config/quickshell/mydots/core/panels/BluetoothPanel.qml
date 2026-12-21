import QtQuick
import QtQuick.Layouts
import ".."
import "."

// BluetoothPanel.qml — adapter state, connected devices and the manager.
Item {
    id: root

    property var widget

    readonly property string state: root.widget ? root.widget.state : ""
    readonly property bool disabled: state.startsWith("disabled")
    readonly property bool linked: !disabled && !state.startsWith("disconnected")

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    function actionRow(label, note, icon, action) {
        return { label: label, note: note, icon: icon, action: action }
    }

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰂯"
            title: "Bluetooth"
            sub: root.disabled ? "adapter off" : (root.linked ? "connected" : "disconnected")
            meta: root.widget ? root.widget.label : ""
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Item {
            width: parent.width
            height: 92

            Rectangle {
                anchors.centerIn: parent
                width: 84
                height: 84
                radius: 42
                color: root.linked ? Qt.rgba(139 / 255, 213 / 255, 202 / 255, 0.12) : Theme.chip
                border.width: 1
                border.color: root.linked ? Theme.accentSoft : Theme.line

                Text {
                    anchors.centerIn: parent
                    text: "󰂯"
                    color: root.linked ? Theme.accent : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 36
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.widget ? root.widget.label : ""
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 22
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Rectangle {
            width: parent.width
            height: 38
            radius: 9
            color: refreshHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

            HoverHandler { id: refreshHover }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "󰑐"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 13
                }
                Text {
                    Layout.fillWidth: true
                    text: "Refresh devices"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.widget.refresh()
            }
        }

        Rectangle {
            width: parent.width
            height: 38
            radius: 9
            color: managerHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

            HoverHandler { id: managerHover }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "󰂱"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 13
                }
                Text {
                    Layout.fillWidth: true
                    text: "Open blueman"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.widget.openManager()
            }
        }
    }
}
