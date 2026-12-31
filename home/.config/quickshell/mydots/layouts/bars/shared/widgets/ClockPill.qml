import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../../core"

RowLayout {
    id: root

    spacing: 6

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        text: Qt.formatDateTime(clock.date, "hh:mm")
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 14
        font.bold: true
    }
    Text {
        text: Qt.formatDateTime(clock.date, "ddd dd/MM")
        color: Theme.muted
        font.family: Theme.font
        font.pixelSize: 12
    }
}
