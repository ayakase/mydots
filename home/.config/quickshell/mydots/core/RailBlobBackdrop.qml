// RailBlobBackdrop.qml — SDF blob background for a panel expanding out of the
// left rail. Reuses the bar/panel blob shader rotated 90° so the bar becomes
// the vertical rail on the left and the panel grows to its right with a
// smooth-min fillet, matching Caelestia's panel/frame merge.
import QtQuick
import "."

Item {
    id: rbb

    anchors.fill: parent
    property Item target: null
    property real railWidth: ShellLayout.railWidth
    property real panelRadius: ShellLayout.railCorner
    property real smoothing: 20
    property real borderWidth: 0
    property color fillColor: Theme.bg

    readonly property real tx: target ? target.x : 0
    readonly property real ty: target ? target.y : 0
    readonly property real tw: target ? target.width : 0
    readonly property real th: target ? target.height : 0

    visible: target !== null && tx + tw > railWidth - smoothing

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

            property real resW: rot.width
            property real resH: rot.height
            property real barH: rbb.railWidth
            property real barRadius: 0
            property real smoothing: rbb.smoothing
            property real panelRadius: rbb.panelRadius
            property real borderW: rbb.borderWidth
            property color fillColor: "transparent"
            property color borderColor: "transparent"

            property real p0On: 1.0
            property real p0cx: rot.width - (rbb.ty + rbb.th / 2)
            property real p0cy: rbb.tx + rbb.tw / 2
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
