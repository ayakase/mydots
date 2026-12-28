import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    id: root

    spacing: 6

    function toggle() { media.toggle() }
    function seek(delta) { media.seek(delta) }

    Media { id: media }
    Cava { id: cava }
}
