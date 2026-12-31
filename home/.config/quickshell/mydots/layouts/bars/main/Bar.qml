// main/Bar.qml — the default top bar: flat band with centre-pinned workspaces.
import QtQuick
import QtQuick.Layouts
import "../shared"
import "../../../core"

BarScaffold {
    id: bar

    bandHeight: 43
    edgeInset: 20
    itemSpacing: 6
    sectionGap: 6
    panelRadius: 32

    readonly property real sepExtra: Math.max(0, bar.sectionGap - bar.itemSpacing)

    Item {
        id: leftZone

        anchors.left: parent.left
        anchors.leftMargin: ShellLayout.railWidth + bar.edgeInset
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: Math.max(0, (parent.width - centerZone.width) / 2
            - ShellLayout.railWidth - bar.edgeInset - bar.itemSpacing)

        RowLayout {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: bar.itemSpacing

            BarWidget { bar: bar; type: "specs"; panelKey: "system" }
            BarSep { extraMargin: bar.sepExtra }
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

            BarWidget { bar: bar; type: "power" }
            BarWidget { bar: bar; type: "caffeine" }
            BarWidget { bar: bar; type: "media" }
            BarSep { extraMargin: bar.sepExtra }
            BarWidget { bar: bar; type: "notifications" }
            BarWidget { bar: bar; type: "mail" }
            BarWidget { bar: bar; type: "clock" }
            BarSep { extraMargin: bar.sepExtra }
            BarWidget { bar: bar; type: "bluetooth" }
            BarWidget { bar: bar; type: "quick" }
            BarSep { extraMargin: bar.sepExtra }
            BarWidget { bar: bar; type: "ports" }
            BarWidget { bar: bar; type: "privacy" }
            BarWidget { bar: bar; type: "tray" }
        }
    }
}
