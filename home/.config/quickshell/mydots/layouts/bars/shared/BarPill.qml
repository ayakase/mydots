// BarPill.qml — optional rounded container for grouping widgets inside a
// code-defined bar. Each bar chooses its own fills/borders/radii/padding.
import QtQuick
import QtQuick.Layouts
import "../../../core"

Rectangle {
    id: root

    property bool bordered: true
    property bool filled: true
    property color fillColor: Theme.alpha(Theme.fg, 0.05)
    property color borderColor: Theme.alpha(Theme.fg, 0.14)
    property int borderThickness: 1
    property real pillRadius: 16
    property real paddingX: 10
    property real paddingY: 0
    property real itemGap: 6
    property alias spacing: row.spacing

    default property alias content: row.data

    implicitWidth: row.implicitWidth + root.paddingX * 2
    implicitHeight: row.implicitHeight + root.paddingY * 2
    radius: root.pillRadius
    color: root.filled ? root.fillColor : "transparent"
    border.width: root.bordered ? root.borderThickness : 0
    border.color: root.borderColor
    Layout.alignment: Qt.AlignVCenter

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: root.itemGap
    }
}
