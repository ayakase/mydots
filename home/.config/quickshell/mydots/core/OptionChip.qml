// OptionChip.qml — compact selectable pill used for Aura modes/speed/direction.
import QtQuick
import "."

Rectangle {
    id: root

    property string label: ""
    property bool on: false
    property bool focused: false
    signal clicked()

    readonly property bool hot: root.focused || chipMouse.containsMouse

    implicitWidth: labelText.implicitWidth + 20
    implicitHeight: 28
    radius: 9

    color: root.hot
        ? Theme.alpha(Theme.mix(Theme.bg, Theme.accent, 0.34), 0.94)
        : (root.on ? Theme.alpha(Theme.accent, 0.10) : Theme.alpha(Theme.fg, 0.03))
    border.width: 1
    border.color: root.hot ? Theme.accent : (root.on ? Theme.accentSoft : Theme.line)

    Text {
        id: labelText

        anchors.centerIn: parent
        text: root.label
        color: root.hot ? Theme.fg : (root.on ? Theme.accent : Theme.fg)
        font.family: Theme.font
        font.pixelSize: 10
        font.bold: root.hot || root.on
    }

    MouseArea {
        id: chipMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
