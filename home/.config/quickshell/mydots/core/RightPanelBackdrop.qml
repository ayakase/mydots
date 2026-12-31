// RightPanelBackdrop.qml — SDF blob background for a right-side panel that
// slides in from the right frame border. Reuses blob.frag.qsb rotated +90°:
// the shader bar becomes the vertical right border, and the panel blob merges
// into it with a smooth-min fillet while sliding from the right edge.
import QtQuick
import "."

Item {
    id: rbb

    anchors.fill: parent
    property Item target: null
    property real edge: ShellLayout.railBorder
    property real panelRadius: ShellLayout.railCorner
    property real smoothing: 20
    property color fillColor: Theme.bg

    readonly property real tx: target ? target.x : 0
    readonly property real ty: target ? target.y : 0
    readonly property real tw: target ? target.width : 0
    readonly property real th: target ? target.height : 0

    visible: target !== null && tx + tw > edge && tx < width

    function applyColor() {
        const c = rbb.fillColor
        sh.fillColor = Qt.rgba(c.r, c.g, c.b, c.a)
        sh.borderColor = sh.fillColor
    }

    Component.onCompleted: Qt.callLater(rbb.applyColor)
    onVisibleChanged: if (rbb.visible) Qt.callLater(rbb.applyColor)
    onFillColorChanged: rbb.applyColor()

    Connections {
        target: Theme
        function onBgChanged() { rbb.applyColor() }
    }

    Item {
        id: rot

        width: rbb.height
        height: rbb.width
        x: rbb.width
        y: 0
        rotation: 90
        transformOrigin: Item.TopLeft

        ShaderEffect {
            id: sh
            anchors.fill: parent
            width: rot.width
            height: rot.height

            property real resW: rot.width
            property real resH: rot.height
            property real barH: rbb.edge
            property real barRadius: 0
            property real smoothing: rbb.smoothing
            property real panelRadius: rbb.panelRadius
            property real borderW: 0
            property color fillColor: "transparent"
            property color borderColor: "transparent"

            property real p0On: 1.0
            property real p0cx: rbb.ty + rbb.th / 2
            property real p0cy: rot.height - rbb.tx - rbb.tw / 2
            property real p0hw: rbb.th / 2
            property real p0hh: rbb.tw / 2
            property real p0im00: 1
            property real p0im01: 0
            property real p0im10: 0
            property real p0im11: 1
            property real p0minEig: 1

            property real p1On: 0
            property real p1cx: 0
            property real p1cy: 0
            property real p1hw: 0
            property real p1hh: 0
            property real p1im00: 1
            property real p1im01: 0
            property real p1im10: 0
            property real p1im11: 1
            property real p1minEig: 1

            fragmentShader: "shaders/blob.frag.qsb"
        }
    }
}
