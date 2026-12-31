// pills/Bar.qml — multi-pill bar mirroring the original Waybar groups:
// left: [battery cpu memory temps fan] [power profile] [caffeine clock]
//       [now playing cava]
// centre: [workspaces]
// right: [openrouter] [bluetooth] [backlight volume mic updates keybinds]
//        [network] [privacy tray]
import QtQuick
import QtQuick.Layouts
import "../shared"
import "../../../core"

BarScaffold {
    id: bar

    bandHeight: 42
    edgeInset: 10
    itemSpacing: 6
    sectionGap: 6
    panelRadius: 24
    barSurface: false

    component Pill: BarPill {
        fillColor: Theme.alpha(Theme.mix(Theme.bg, Theme.fg, 0.055), 0.94)
        borderColor: Theme.alpha(Theme.fg, 0.11)
        pillRadius: 15
        paddingX: 12
        paddingY: 3
        itemGap: 8
    }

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

            Pill {
                BarWidget { bar: bar; type: "battery" }
                BarWidget { bar: bar; type: "cpu" }
                BarWidget { bar: bar; type: "memory" }
                BarWidget { bar: bar; type: "temps" }
                BarWidget { bar: bar; type: "fan" }
            }
            Pill {
                BarWidget { bar: bar; type: "power" }
            }
            Pill {
                BarWidget { bar: bar; type: "caffeine" }
                BarWidget { bar: bar; type: "clock" }
            }
            Pill {
                BarWidget { bar: bar; type: "track" }
                BarWidget { bar: bar; type: "cava" }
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

            Pill {
                paddingX: 7
                fillColor: Theme.alpha(Theme.accent, 0.10)
                borderColor: Theme.alpha(Theme.accent, 0.34)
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

            Pill {
                BarWidget { bar: bar; type: "openrouter" }
            }
            Pill {
                BarWidget { bar: bar; type: "bluetooth" }
            }
            Pill {
                BarWidget { bar: bar; type: "backlight" }
                BarWidget { bar: bar; type: "volume" }
                BarWidget { bar: bar; type: "mic" }
                BarWidget { bar: bar; type: "updates" }
                BarWidget { bar: bar; type: "keybind" }
            }
            Pill {
                BarWidget { bar: bar; type: "network" }
            }
            Pill {
                BarWidget { bar: bar; type: "privacy" }
                BarWidget { bar: bar; type: "tray" }
            }
        }
    }
}
