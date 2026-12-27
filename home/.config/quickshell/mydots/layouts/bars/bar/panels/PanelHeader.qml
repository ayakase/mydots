import QtQuick
import QtQuick.Layouts
import "../../../../core"

// PanelHeader.qml — the small title row every detail panel starts with.
Item {
    id: h

    property string icon: ""
    property string title: ""
    property string sub: ""
    property string meta: ""

    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 6

        Text {
            visible: h.icon !== ""
            text: h.icon
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 14
        }
        Text {
            text: h.title
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 13
            font.bold: true
        }
        Text {
            visible: h.sub !== "" || h.meta !== ""
            text: "·"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 11
        }
        Text {
            Layout.fillWidth: true
            visible: h.sub !== ""
            text: h.sub
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 11
            elide: Text.ElideRight
        }
        Text {
            visible: h.meta !== ""
            text: h.meta
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 11
        }
    }
}
