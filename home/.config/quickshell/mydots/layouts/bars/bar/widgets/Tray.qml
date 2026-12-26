import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../../../../core"

Item {
    id: w

    implicitWidth: items.implicitWidth
    implicitHeight: 16

    RowLayout {
        id: items
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: SystemTray.items

            Item {
                required property var modelData
                implicitWidth: 16
                implicitHeight: 16

                IconImage {
                    anchors.fill: parent
                    source: modelData.icon
                    asynchronous: true
                    mipmap: true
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
    }
}
