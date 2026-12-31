import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// CaffeinePanel.qml — big idle inhibitor switch.
Item {
    id: root

    property var widget
    readonly property bool enabled: root.widget ? root.widget.enabled : false

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 12

        PanelHeader {
            width: parent.width
            icon: "󰅶"
            title: "Caffeine"
            sub: "keep the session awake"
            meta: root.enabled ? "active" : "off"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Item {
            width: parent.width
            height: 120

            Rectangle {
                anchors.centerIn: parent
                width: 96
                height: 96
                radius: 48
                color: root.enabled ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16)
                                    : Theme.chip
                border.width: 1
                border.color: root.enabled ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.55)
                                           : Theme.line

                Behavior on color {
                    ColorAnimation { duration: Motion.dur(Motion.normal) }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰅶"
                    color: root.enabled ? Theme.green : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 44
                    scale: cafeHover.hovered ? 1.06 : 1

                    Behavior on scale {
                        NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
                    }
                }

                HoverHandler {
                    id: cafeHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.widget.toggle()
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.enabled ? "idle, suspend and lock inhibitors are on"
                               : "click the cup to keep the session awake"
            color: root.enabled ? Theme.green : Theme.muted
            font.family: Theme.font
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        RowLayout {
            width: parent.width

            Text {
                text: "systemd-inhibit"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.enabled ? "running" : "stopped"
                color: root.enabled ? Theme.green : Theme.dim
                font.family: Theme.font
                font.pixelSize: 10
            }
        }
    }
}
