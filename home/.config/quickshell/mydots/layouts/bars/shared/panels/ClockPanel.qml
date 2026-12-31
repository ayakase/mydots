import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../../core"
import "."

// ClockPanel.qml — big clock plus the current month's calendar.
Item {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    readonly property date date: clock.date

    readonly property int year: root.date.getFullYear()
    readonly property int month: root.date.getMonth()
    readonly property int todayDate: root.date.getDate()
    // monday-first
    readonly property int firstDow: (new Date(root.year, root.month, 1).getDay() + 6) % 7
    readonly property int daysInMonth: new Date(root.year, root.month + 1, 0).getDate()
    readonly property var weekdayNames: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    readonly property real dayProgress: (
        root.date.getHours() * 3600 + root.date.getMinutes() * 60 + root.date.getSeconds()
    ) / 86400

    function dayAt(index) {
        const d = index - root.firstDow + 1
        return (d >= 1 && d <= root.daysInMonth) ? d : 0
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰥔"
            title: "Clock"
            sub: Qt.formatDateTime(root.date, "dddd")
            meta: Qt.formatDateTime(root.date, "dd MMM yyyy")
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        RowLayout {
            width: parent.width

            Text {
                text: Qt.formatDateTime(root.date, "hh:mm")
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 34
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Column {
                spacing: 2
                Layout.alignment: Qt.AlignVCenter

                Text {
                    text: Qt.formatDateTime(root.date, "ss")
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.bold: true
                }
                Text {
                    text: "sec"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 4
            radius: 2
            color: Theme.chip

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.dayProgress))
                height: parent.height
                radius: 2
                color: Theme.accent
            }
        }

        RowLayout {
            width: parent.width

            Text {
                text: "day"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
            Item { Layout.fillWidth: true }
            Text {
                text: Math.round(root.dayProgress * 100) + "%"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
        }

        Text {
            text: Qt.formatDateTime(new Date(root.year, root.month, 1), "MMMM yyyy")
            color: Theme.teal
            font.family: Theme.font
            font.pixelSize: 12
            font.bold: true
        }

        // weekday header
        Grid {
            width: parent.width
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: root.weekdayNames

                Text {
                    required property var modelData
                    width: (parent.width - 6 * 2) / 7
                    height: 20
                    text: modelData
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        Grid {
            width: parent.width
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: 42

                Item {
                    required property int index
                    readonly property int day: root.dayAt(index)
                    readonly property bool today: day === root.todayDate

                    width: (parent.width - 6 * 2) / 7
                    height: 28

                    Rectangle {
                        anchors.centerIn: parent
                        width: 26
                        height: 26
                        radius: 8
                        color: parent.today ? Theme.accent : "transparent"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: parent.day > 0 ? parent.day : ""
                        color: parent.day === 0 ? "transparent"
                             : (parent.today ? Theme.on : Theme.fg)
                        font.family: Theme.font
                        font.pixelSize: 11
                        font.bold: parent.today
                    }
                }
            }
        }
    }
}
