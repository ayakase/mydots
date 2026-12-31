import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// OpenRouterPanel.qml — credit balance and daily usage.
Item {
    id: root

    property var widget

    readonly property var d: root.widget ? root.widget.data : ({})

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 8

        Item {
            width: parent.width
            height: 18

            RowLayout {
                anchors.fill: parent
                spacing: 6

                Text {
                    text: "OpenRouter"
                    color: Theme.teal
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.bold: true
                }
                Text {
                    text: "·"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.widget && root.widget.available ? "usage details"
                        : (root.d.error || "no data")
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
                Text {
                    text: root.widget && root.widget.available ? "updated " + root.d.updated : ""
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Text {
            text: "Balance"
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 12
            font.bold: true
        }

        RowLayout {
            width: parent.width
            spacing: 10

            Rectangle {
                Layout.fillWidth: true
                height: 12
                radius: 6
                color: Theme.chip

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1,
                        (root.d.percent_left || 0) / 100))
                    height: parent.height
                    radius: 6
                    color: Theme.green

                    Behavior on width {
                        NumberAnimation {
                            duration: Motion.dur(Motion.slow)
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
            Text {
                text: root.widget.money(root.d.remaining) + " / "
                    + root.widget.money(root.d.credits)
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }
            Text {
                text: (root.d.percent_left === undefined ? "--"
                    : root.d.percent_left) + "% left"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        RowLayout {
            width: parent.width

            Text {
                text: "total spent"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.widget.money(root.d.spent)
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        Text {
            text: "Usage"
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 12
            font.bold: true
        }

        Column {
            width: parent.width
            spacing: 3

            RowLayout {
                width: parent.width
                Text {
                    Layout.preferredWidth: 170
                    Layout.fillWidth: false
                    Layout.maximumWidth: 170
                    text: "this month (UTC)"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.widget.money(root.d.month)
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }
            RowLayout {
                width: parent.width
                Text {
                    Layout.preferredWidth: 170
                    Layout.fillWidth: false
                    Layout.maximumWidth: 170
                    text: "last 30 days"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.widget.money(root.d.d30) + "   ·   "
                        + (root.d.req30 === undefined ? "--" : root.d.req30)
                        + " requests"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }
            RowLayout {
                width: parent.width
                Text {
                    Layout.preferredWidth: 170
                    Layout.fillWidth: false
                    Layout.maximumWidth: 170
                    text: "7-day average"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: true
                    text: root.widget.money(root.d.avg7) + "/day"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }
            RowLayout {
                width: parent.width
                Text {
                    Layout.preferredWidth: 170
                    Layout.fillWidth: false
                    Layout.maximumWidth: 170
                    text: "estimated left"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    Layout.fillWidth: false
                    text: root.d.days_left === undefined || root.d.days_left === null
                        ? "—" : "~" + root.d.days_left + " days"
                    color: root.d.days_left !== undefined && root.d.days_left !== null
                           && root.d.days_left <= 3 ? Theme.red : Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    text: "  (7-day pace)"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }
        }

        Text {
            text: "Last 7 days (UTC)"
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 12
            font.bold: true
        }

        Column {
            width: parent.width
            spacing: 2

            Repeater {
                model: root.d.days || []

                RowLayout {
                    required property var modelData
                    width: parent.width
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 42
                        text: modelData.date
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 8
                        radius: 4
                        color: Theme.chip

                        Rectangle {
                            width: {
                                const max = root.widget.weekdayMax(root.d.days)
                                return parent.width * (max > 0
                                    ? Math.min(1, Number(modelData.usage) / max) : 0)
                            }
                            height: parent.height
                            radius: 4
                            color: modelData.today ? Theme.accent : Theme.teal
                        }
                    }
                    Text {
                        Layout.preferredWidth: 56
                        horizontalAlignment: Text.AlignRight
                        text: "$" + Number(modelData.usage || 0).toFixed(3)
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.preferredWidth: 58
                        horizontalAlignment: Text.AlignRight
                        text: modelData.requests + " req"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.preferredWidth: 58
                        text: modelData.today ? "today" : ""
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
