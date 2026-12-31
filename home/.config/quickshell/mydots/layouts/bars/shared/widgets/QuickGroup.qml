import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    id: root

    spacing: 8

    Backlight { stats: SystemStats.stats }
    Volume { level: SystemStats.vol; muted: SystemStats.volMuted }
    Mic { level: SystemStats.micLevel; muted: SystemStats.micMuted }
}
