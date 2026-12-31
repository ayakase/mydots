// pills/Bar.qml — demo of a code-defined multi-pill bar: each group of
// widgets lives in its own bordered BarPill and can be styled freely here.
import QtQuick
import QtQuick.Layouts
import "../shared"
import "../../../core"

BarScaffold {
    id: bar

    bandHeight: 46
    edgeInset: 16
    itemSpacing: 10
    sectionGap: 10
    panelRadius: 32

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

            BarPill {
                BarWidget { bar: bar; type: "specs"; panelKey: "system" }
            }
            BarPill {
                BarWidget { bar: bar; type: "network" }
                BarWidget { bar: bar; type: "opencode" }
            }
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

            BarPill {
                fillColor: Theme.alpha(Theme.accent, 0.10)
                borderColor: Theme.alpha(Theme.accent, 0.38)
                BarWidget { bar: bar; type: "workspaces" }
            }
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

            BarPill {
                BarWidget { bar: bar; type: "power" }
                BarWidget { bar: bar; type: "caffeine" }
            }
            BarPill {
                BarWidget { bar: bar; type: "media" }
            }
            BarPill {
                BarWidget { bar: bar; type: "notifications" }
                BarWidget { bar: bar; type: "mail" }
                BarWidget { bar: bar; type: "clock" }
            }
            BarPill {
                BarWidget { bar: bar; type: "bluetooth" }
                BarWidget { bar: bar; type: "quick" }
            }
            BarPill {
                BarWidget { bar: bar; type: "ports" }
                BarWidget { bar: bar; type: "privacy" }
                BarWidget { bar: bar; type: "tray" }
            }
        }
    }
}
