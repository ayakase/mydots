// BarSep.qml — thin vertical separator used between groups in a bar layout.
import QtQuick
import QtQuick.Layouts
import "../../../core"

Item {
    id: root

    property real extraMargin: 0

    implicitWidth: 1
    implicitHeight: 16
    Layout.leftMargin: root.extraMargin
    Layout.rightMargin: root.extraMargin
    Layout.alignment: Qt.AlignVCenter

    Rectangle {
        anchors.centerIn: parent
        width: 1
        height: 16
        color: Theme.alpha(Theme.fg, 0.14)
    }
}
