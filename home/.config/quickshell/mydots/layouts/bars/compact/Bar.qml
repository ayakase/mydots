// compact/Bar.qml — slimmer bar with only the essentials.
import QtQuick
import QtQuick.Layouts
import "../shared"
import "../../../core"

BarScaffold {
    id: bar

    bandHeight: 36
    edgeInset: 14
    itemSpacing: 5
    sectionGap: 6
    panelRadius: 22

    Item {
        id: leftZone

        anchors.left: parent.left
        anchors.leftMargin: bar.edgeInset
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: Math.max(0, (parent.width - centerZone.width) / 2
            - bar.edgeInset - bar.itemSpacing)

        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: bar.itemSpacing

            BarWidget { bar: bar; type: "network" }
            BarWidget { bar: bar; type: "opencode" }
        }
    }

    Item {
        id: centerZone

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: centerRow.implicitWidth

        RowLayout {
            id: centerRow
            anchors.centerIn: parent
            spacing: bar.itemSpacing

            BarWidget { bar: bar; type: "workspaces" }
        }
    }

    Item {
        id: rightZone

        anchors.right: parent.right
        anchors.rightMargin: bar.edgeInset
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: leftZone.width

        RowLayout {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: bar.itemSpacing

            BarWidget { bar: bar; type: "notifications" }
            BarWidget { bar: bar; type: "mail" }
            BarWidget { bar: bar; type: "clock" }
            BarWidget { bar: bar; type: "quick" }
        }
    }
}
