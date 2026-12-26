import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../../../../core"
import "."

// TrayPanel.qml — system tray items with their real icons.
Item {
    id: root

    readonly property var items: SystemTray.items.values

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 8

        PanelHeader {
            width: parent.width
            icon: "󰍹"
            title: "Tray"
            sub: "background applets"
            meta: root.items.length + " items"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Repeater {
            model: root.items

            Rectangle {
                required property var modelData

                width: body.width
                height: 34
                radius: 8
                color: trayHover.hovered ? Theme.chip : "transparent"

                HoverHandler { id: trayHover }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    IconImage {
                        implicitWidth: 18
                        implicitHeight: 18
                        source: modelData.icon
                        asynchronous: true
                        mipmap: true
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.title || modelData.tooltip || "item"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) modelData.secondaryActivate()
                        else modelData.activate()
                    }
                    onWheel: (wheel) => modelData.scroll(wheel.angleDelta.y > 0 ? 1 : -1)
                }
            }
        }

        Text {
            width: parent.width
            visible: root.items.length === 0
            text: "no tray items"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 10
        }
    }
}
