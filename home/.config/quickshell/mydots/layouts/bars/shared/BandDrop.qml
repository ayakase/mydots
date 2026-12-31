// BandDrop.qml — dropdown panel owned by the top bar.
//
// Reveal + handoff: opening slides the full panel blob down
// from behind the bar (opaque background driven by BlobBackdrop, content
// fades/moves with it, BlobPhysics stretches the blob while it travels). When
// switching straight from one open panel to another, the SAME blob rect
// interpolates (travels + resizes/morphs) from the outgoing panel's current
// rect to this panel's target rect, while old content fades out in place and
// new content fades in clipped to the travelling shape. The smooth-min fillet
// stays attached to the bar the whole time. No separate window/card.
import QtQuick
import "."
import "../../../core"

Item {
    id: pop

    anchors.fill: parent
    visible: life.shown
    z: 2

    required property string panelId
    property Item anchorItem
    property real panelWidth: 420
    property real barBottom: 42
    property bool floating: false
    property color fillColor: Theme.bg
    property color borderColor: Theme.line
    property real panelRadius: 28

    property real anchorX: 0
    property real anchorW: 0

    default property alias content: body.data

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias progress: life.progress
    readonly property alias blobPhysics: phys

    readonly property real targetW: pop.panelWidth
    // same content metrics as the old attached card
    readonly property real targetH: Math.max(80, body.implicitHeight + 32)

    readonly property real panelX: {
        const cx = pop.anchorX + pop.anchorW / 2
        const maxX = Math.max(8, pop.width - pop.targetW - 8)
        return Math.round(Math.max(8, Math.min(maxX, cx - pop.targetW / 2)))
    }

    // Hidden panel sits behind the bar at
    // -(height + 5); as progress goes 1 -> 0 (closing) it lifts back under the
    // bar. Both rect and content move together; only the blob is opaque.
    readonly property real hiddenOffset: pop.targetH + 5
    readonly property real panelY: pop.barBottom - pop.hiddenOffset * (1 - life.progress)

    // Panel handoff: when another panel takes over while
    // this one is open, the single blob rect interpolates from the outgoing
    // panel's current geometry to the incoming panel's target geometry
    // (travel + shape-shift) instead of one closing and the other opening.
    property bool handoffOut: false
    property var handoffFrom: null
    property real morphT: 1
    property real outOpacity: 1

    readonly property bool morphing: pop.handoffFrom !== null
    readonly property bool incomingMorph: pop.morphing && !pop.handoffOut

    function handoffRect() {
        return { x: pop.blobX, y: pop.blobY, w: pop.blobW, h: pop.blobH }
    }

    function beginHandoffFrom(rect) {
        if (!rect) return false
        pop.handoffFrom = rect
        pop.morphT = 0
        return true
    }

    function beginHandoffOut() {
        pop.handoffOut = true
    }

    function morphMix(key, target) {
        const f = pop.handoffFrom
        if (!f) return target
        return f[key] + (target - f[key]) * pop.morphT
    }

    function finishHandoffOut() {
        if (Panels.active === pop.panelId) return
        Panels.endClose(pop.panelId)
        life.reset()
        pop.handoffFrom = null
        pop.morphT = 1
        pop.handoffOut = false
        pop.outOpacity = 1
    }

    readonly property real blobX: pop.morphMix("x", pop.panelX)
    readonly property real blobY: pop.morphMix("y", pop.panelY)
    readonly property real blobW: Math.max(1, pop.morphMix("w", pop.targetW))
    readonly property real blobH: Math.max(1, pop.morphMix("h", pop.targetH))
    readonly property real blobCX: pop.blobX + pop.blobW / 2
    readonly property real blobCY: pop.blobY + pop.blobH / 2
    readonly property real blobHW: pop.blobW / 2
    readonly property real blobHH: pop.blobH / 2

    readonly property bool blobVisible: life.shown && life.progress > 0.0001
        && !pop.handoffOut
    // wrapper opacity is 1 - offsetScale = progress
    readonly property real baseOpacity: Math.max(0, Math.min(1, life.progress))
    // old content fades in place (outOpacity); new content fades in while the
    // blob travels (morphT)
    readonly property real contentOpacity: pop.baseOpacity * pop.outOpacity
        * (pop.incomingMorph
            ? Math.max(0, Math.min(1, (pop.morphT - 0.12) / 0.62))
            : 1)

    SurfaceState {
        id: life
        openDuration: Motion.spatial
        closeDuration: Motion.spatial
        openEasing: Motion.spatialSpline
        closeEasing: Motion.spatialSpline
        openCurve: Motion.spatialCurve
        closeCurve: Motion.spatialCurve
        onClosed: Panels.endClose(pop.panelId)
    }

    BlobPhysics {
        id: phys
        active: life.shown && !pop.handoffOut
        center: Qt.point(pop.blobCX, pop.blobCY)
    }

    NumberAnimation {
        id: morphAnim
        target: pop
        property: "morphT"
        from: 0
        to: 1
        duration: Motion.reduced ? 0 : Motion.spatial
        easing.type: Motion.spatialSpline
        easing.bezierCurve: Motion.spatialCurve
        onFinished: pop.handoffFrom = null
    }

    // outgoing content fades in place
    NumberAnimation {
        id: outFade
        target: pop
        property: "outOpacity"
        to: 0
        duration: Motion.dur(Motion.fast)
        easing.type: Motion.linear
        onFinished: pop.finishHandoffOut()
    }

    function refreshAnchor() {
        if (!pop.anchorItem) return
        const q = pop.anchorItem.mapToItem(pop, 0, 0)
        pop.anchorX = q.x
        pop.anchorW = pop.anchorItem.width
    }

    Component.onCompleted: {
        Panels.registerDrop(pop.panelId, pop)
        pop.refreshAnchor()
        if (Panels.active === pop.panelId) life.show()
    }
    Component.onDestruction: Panels.unregisterDrop(pop.panelId, pop)
    onAnchorItemChanged: refreshAnchor()

    Connections {
        target: Panels
        function onActiveChanged() {
            hoverClose.stop()
            if (Panels.active === pop.panelId) {
                Panels.cancelClose(pop.panelId)
                pop.refreshAnchor()
                outFade.stop()
                pop.outOpacity = 1
                pop.handoffOut = false
                if (pop.handoffFrom) {
                    // blob is already flying in from the outgoing panel;
                    // open the surface at its destination and just morph
                    life.showNow()
                    morphAnim.restart()
                } else {
                    life.show()
                }
            } else if (pop.handoffOut) {
                // our blob was handed to the incoming panel; fade content in
                // place, then close invisibly
                morphAnim.stop()
                if (life.open || life.shown) Panels.beginClose(pop.panelId)
                outFade.restart()
            } else {
                if (life.open || life.shown) Panels.beginClose(pop.panelId)
                life.hide()
            }
        }
    }

    Timer {
        interval: 150
        repeat: true
        running: true
        onTriggered: pop.refreshAnchor()
    }

    // Floating bar mode: no merged blob strip, so each panel draws its own
    // rounded card. Geometry follows the same blob rect/handoff physics and
    // stays clipped below the bar band so it slides out from under the pills.
    Item {
        id: floatingBg

        visible: pop.floating
        x: 0
        y: pop.barBottom
        width: pop.width
        height: Math.max(0, pop.height - pop.barBottom)
        clip: true

        Rectangle {
            x: pop.blobX
            y: pop.blobY - pop.barBottom
            width: pop.blobW
            height: pop.blobH
            radius: pop.panelRadius
            color: pop.fillColor
            border.width: 1
            border.color: pop.borderColor
            antialiasing: true
        }
    }

    // Full target area while the panel is open. Content is clipped inside it;
    // the HoverHandler lives on the parent so hold still works while the blob
    // is expanding and over child controls.
    Item {
        id: hitArea

        x: pop.panelX
        y: pop.barBottom
        width: pop.targetW
        height: pop.targetH
        visible: life.shown

        HoverHandler {
            id: cardHover
            enabled: life.open && !pop.handoffOut
            onHoveredChanged: {
                Panels.hold = hovered
                if (hovered) hoverClose.stop()
                else hoverClose.restart()
            }
        }

        Timer {
            id: hoverClose
            interval: Motion.hoverOut
            onTriggered: {
                if (Panels.active === pop.panelId && life.open
                        && !Panels.hold && !cardHover.hovered) Panels.close()
            }
        }

        // Clip starts at the bar underside so the part of the content still
        // behind the bar is hidden (as if the bar covered it,
        // draw order). The content block itself translates from above the bar
        // down to its final position, so the bottom of the panel emerges first.
        Item {
            id: contentClip

            x: 0
            y: 0
            // during a handoff keep the fading-in content inside the morphing
            // blob rect so it never spills past a narrower travelling shape
            width: pop.incomingMorph
                ? Math.max(1, Math.min(pop.targetW, pop.blobW)) : pop.targetW
            height: pop.incomingMorph
                ? Math.max(1, Math.min(pop.targetH + 12, pop.blobH))
                : pop.targetH + 12
            clip: true
            opacity: pop.contentOpacity

            Item {
                id: contentMover

                x: 0
                y: pop.panelY - pop.barBottom
                width: pop.targetW
                height: pop.targetH

                Item {
                    id: pivot

                    x: pop.targetW / 2
                    y: pop.targetH / 2
                    width: 0
                    height: 0

                    // symmetric 2x2 deformation around the panel centre,
                    // matching the shader's inverse-deformed background rect
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            phys.m00, phys.m01, 0, 0,
                            phys.m01, phys.m11, 0, 0,
                            0, 0, 1, 0,
                            0, 0, 0, 1)
                    }

                    Item {
                        id: bodyHost

                        x: -pop.targetW / 2
                        y: -pop.targetH / 2
                        width: pop.targetW
                        height: pop.targetH

                        Column {
                            id: body
                            x: 16
                            y: 14
                            width: pop.targetW - 32
                            spacing: 8
                        }
                    }
                }
            }
        }
    }
}
