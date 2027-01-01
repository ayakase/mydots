// LeftPanelBackdrop.qml — SDF blob background for a panel growing out of the
// left rail. Reuses blob.frag.qsb rotated -90° so the bar becomes the vertical
// left rail and the panel slides right out of it with a smooth-min fillet,
// mirroring the top-bar dropdown blob effect.
import QtQuick
import "."

Item {
    id: rbb

    anchors.fill: parent
    property Item target: null
    property bool active: true
    property real edge: ShellLayout.railWidth
    property real panelRadius: ShellLayout.panelRadius
    property real smoothing: 20
    property color fillColor: Theme.bg

    readonly property real tx: target ? target.x : 0
    readonly property real ty: target ? target.y : 0
    readonly property real tw: target ? target.width : 0
    readonly property real th: target ? target.height : 0

    visible: target !== null && tx + tw > edge - smoothing

    RailBlobPhysics {
        id: phys
        active: rbb.active && rbb.visible
        center: Qt.point(rbb.tx + rbb.tw / 2, rbb.ty + rbb.th / 2)
    }

    readonly property real physM00: phys.m00
    readonly property real physM01: phys.m01
    readonly property real physM11: phys.m11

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
        x: 0
        y: rbb.height
        rotation: -90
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
            property real p0cx: rot.width - (rbb.ty + rbb.th / 2)
            property real p0cy: rbb.tx + rbb.tw / 2
            property real p0hw: rbb.th / 2
            property real p0hh: rbb.tw / 2
            // rotate the screen-space physics inverse matrix into this
            // -90° rotated shader (swaps x/y axes).
            property real p0im00: phys.inv11
            property real p0im01: -phys.inv01
            property real p0im10: -phys.inv01
            property real p0im11: phys.inv00
            property real p0minEig: phys.minEig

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
