// BlobBackdrop.qml — one merged SDF silhouette for the bar and its open
// dropdown panels, ported from Caelestia's Blobs shader approach.
//
// Instead of stacking separate card shapes, the bar strip and up to two
// animated panel rects are unioned with a circular smooth-min in a fragment
// shader. That produces the fluid concave fillet where a panel meets the bar
// underside, the same silhouette gets one border, and the panel rect can be
// deformed by its velocity spring (BlobPhysics) while the content follows.
// No panel means just the bar; transparent pixels still cast the shared shadow.
import QtQuick
import QtQuick.Effects
import "../../../core"

Item {
    id: root

    property Item dropLayer
    property bool busy: false

    property real barHeight: 42
    property real barRadius: 14
    property real panelRadius: 28
    property real smoothing: 20
    property real borderWidth: 1
    property color fillColor: Theme.bg
    property color borderColor: Theme.line

    // panel 0 (active) uniforms
    property real p0On: 0
    property real p0cx: 0
    property real p0cy: 0
    property real p0hw: 0
    property real p0hh: 0
    property real p0im00: 1
    property real p0im01: 0
    property real p0im10: 0
    property real p0im11: 1
    property real p0minEig: 1

    // panel 1 (usually the outgoing panel during a swap) uniforms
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

    function applyPanel(index, panel) {
        const on = panel && panel.blobVisible ? 1 : 0
        const phys = panel ? panel.blobPhysics : null
        if (index === 0) {
            root.p0On = on
            if (on) {
                root.p0cx = panel.blobCX
                root.p0cy = panel.blobCY
                root.p0hw = panel.blobHW
                root.p0hh = panel.blobHH
                root.p0im00 = phys.inv00
                root.p0im01 = phys.inv01
                root.p0im10 = phys.inv10
                root.p0im11 = phys.inv11
                root.p0minEig = phys.minEig
            }
        } else {
            root.p1On = on
            if (on) {
                root.p1cx = panel.blobCX
                root.p1cy = panel.blobCY
                root.p1hw = panel.blobHW
                root.p1hh = panel.blobHH
                root.p1im00 = phys.inv00
                root.p1im01 = phys.inv01
                root.p1im10 = phys.inv10
                root.p1im11 = phys.inv11
                root.p1minEig = phys.minEig
            }
        }
    }

    function clearPanels() {
        root.p0On = 0
        root.p1On = 0
    }

    function sync() {
        const children = root.dropLayer ? root.dropLayer.children : []
        const shown = []
        for (let i = 0; i < children.length; ++i) {
            const c = children[i]
            if (c && c.blobVisible)
                shown.push(c)
        }
        // active panel takes slot 0; an outgoing (or opening) panel goes to slot 1
        shown.sort((a, b) => {
            const pa = a.panelId === Panels.active ? 0 : 1
            const pb = b.panelId === Panels.active ? 0 : 1
            return pa - pb
        })
        root.applyPanel(0, shown[0])
        root.applyPanel(1, shown[1])
    }

    onBusyChanged: {
        if (root.busy) root.sync()
        else root.clearPanels()
    }

    Connections {
        target: Panels
        function onActiveChanged() { root.sync() }
    }

    Timer {
        interval: 16
        repeat: true
        running: root.busy
        onTriggered: root.sync()
    }

    // Shared shadow on the full merged silhouette. The layer item is the
    // shader surface; MultiEffect adds Caelestia's soft 0.7 black shadow.
    Item {
        id: shadowLayer

        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            blurMax: 15
            shadowColor: Qt.alpha("black", 0.7)
        }

        ShaderEffect {
            id: shader

            anchors.fill: parent

            property real resW: width
            property real resH: height
            property real barH: root.barHeight
            property real barRadius: root.barRadius
            property real smoothing: root.smoothing
            property real panelRadius: root.panelRadius
            property real borderW: root.borderWidth
            property color fillColor: root.fillColor
            property color borderColor: root.borderColor

            property real p0On: root.p0On
            property real p0cx: root.p0cx
            property real p0cy: root.p0cy
            property real p0hw: root.p0hw
            property real p0hh: root.p0hh
            property real p0im00: root.p0im00
            property real p0im01: root.p0im01
            property real p0im10: root.p0im10
            property real p0im11: root.p0im11
            property real p0minEig: root.p0minEig

            property real p1On: root.p1On
            property real p1cx: root.p1cx
            property real p1cy: root.p1cy
            property real p1hw: root.p1hw
            property real p1hh: root.p1hh
            property real p1im00: root.p1im00
            property real p1im01: root.p1im01
            property real p1im10: root.p1im10
            property real p1im11: root.p1im11
            property real p1minEig: root.p1minEig

            fragmentShader: "shaders/blob.frag.qsb"
        }
    }
}
