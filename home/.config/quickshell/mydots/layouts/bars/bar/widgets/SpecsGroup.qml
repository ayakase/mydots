import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    id: root

    spacing: 10

    Battery {}
    Cpu { stats: SystemStats.stats }
    Memory { stats: SystemStats.stats }
    Temps { stats: SystemStats.stats }
    Fan { stats: SystemStats.stats }
}
