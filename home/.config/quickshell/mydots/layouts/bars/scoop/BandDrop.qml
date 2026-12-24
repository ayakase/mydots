// BandDrop.qml — dropdown panel owned by the scoop bar.
//
// Caelestia dashboard-style reveal: the full panel blob slides down from behind
// the bar (opaque background driven by BlobBackdrop, content fades/moves with
// it, BlobPhysics stretches the blob while it travels). The smooth-min fillet
// stays attached to the bar through the whole reveal. No separate window/card.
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

    // Caelestia dashboard wrapper: hidden panel sits behind the bar at
    // -(height + 5); as progress goes 1 -> 0 (closing) it lifts back under the
    // bar. Both rect and content move together; only the blob is opaque.
    readonly property real hiddenOffset: pop.targetH + 5
    readonly property real panelY: pop.barBottom - pop.hiddenOffset * (1 - life.progress)

    readonly property real blobW: pop.targetW
    readonly property real blobH: pop.targetH
    readonly property real blobX: pop.panelX
    readonly property real blobY: pop.panelY
    readonly property real blobCX: pop.panelX + pop.targetW / 2
    readonly property real blobCY: pop.panelY + pop.targetH / 2
    readonly property real blobHW: pop.targetW / 2
    readonly property real blobHH: pop.targetH / 2

    readonly property bool blobVisible: life.shown && life.progress > 0.0001
    // wrapper opacity in Caelestia is 1 - offsetScale = progress
    readonly property real contentOpacity: Math.max(0, Math.min(1, life.progress))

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
        active: life.shown
        center: Qt.point(pop.blobCX, pop.blobCY)
    }

    function refreshAnchor() {
        if (!pop.anchorItem) return
        const q = pop.anchorItem.mapToItem(pop, 0, 0)
        pop.anchorX = q.x
        pop.anchorW = pop.anchorItem.width
    }

    Component.onCompleted: {
        pop.refreshAnchor()
        if (Panels.active === pop.panelId) life.show()
    }
    onAnchorItemChanged: refreshAnchor()

    Connections {
        target: Panels
        function onActiveChanged() {
            hoverClose.stop()
            if (Panels.active === pop.panelId) {
                Panels.cancelClose(pop.panelId)
                pop.refreshAnchor()
                life.show()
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
            enabled: life.open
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
        // behind the bar is hidden (as if the bar covered it, like Caelestia's
        // draw order). The content block itself translates from above the bar
        // down to its final position, so the bottom of the panel emerges first.
        Item {
            id: contentClip

            x: 0
            y: 0
            width: pop.targetW
            height: pop.targetH + 12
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
