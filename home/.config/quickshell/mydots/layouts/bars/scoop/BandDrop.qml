// BandDrop.qml — dropdown panel owned by the scoop bar.
//
// Geometry: the card meets the band flush across its top edge and flares
// through AttachedPanel shoulders into the body below.
// Motion: Caelestia-style reveal — the whole card is clipped at the band's
// underside and slides down out of the bar while fading with the same
// progress (Motion.spatial: 500ms expressive spatial cubic-bezier).
// Kept mapped at all times; only the card takes pointer input while open.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "."
import "../../../core"

PanelWindow {
    id: pop

    required property ShellScreen targetScreen
    property string panelId: ""
    property Item anchorItem
    property real panelWidth: 420

    readonly property alias open: life.open

    default property alias content: body.data

    property real anchorX: 0
    property real anchorW: 0
    property real barBottom: 42
    readonly property real shoulder: 18
    readonly property real cardW: pop.panelWidth + pop.shoulder * 2
    readonly property real cardH: Math.max(80, body.implicitHeight + 32)

    // overlap the bar's 1px bottom border where the card meets it (stays
    // above the slot widgets)
    readonly property real tuck: 2
    // full travel including a small margin so progress 0 clears the clip
    readonly property real slide: pop.cardH + pop.tuck + 4
    // spatial easing overshoots ~1.4%; the card settles a few px below the
    // bar while a same-colour neck keeps the top edge visually attached
    readonly property real cardY: -pop.slide * (1 - life.progress)

    readonly property real winX: {
        const cx = pop.anchorX + pop.anchorW / 2
        const maxX = Math.max(8, pop.targetScreen.width - pop.cardW - 8)
        return Math.round(Math.max(8, Math.min(maxX, cx - pop.cardW / 2)))
    }

    screen: pop.targetScreen
    anchors.top: true
    anchors.left: true
    margins.top: 0
    margins.left: pop.winX
    implicitWidth: pop.cardW
    implicitHeight: pop.barBottom + pop.cardH + 12
    color: "transparent"
    visible: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-morph"

    mask: Region { item: maskItem }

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

    Item {
        id: maskItem
        x: 0
        y: pop.barBottom - pop.tuck
        width: life.open ? pop.cardW : 0
        height: life.open ? pop.cardH : 0
    }

    function refreshAnchor() {
        if (!pop.anchorItem) return
        const q = pop.anchorItem.mapToItem(null, 0, 0)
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

    // Clip at the bar underside: the card emerges from behind the band.
    Item {
        id: viewport

        x: 0
        y: pop.barBottom - pop.tuck
        width: pop.cardW
        height: pop.cardH + pop.tuck + 12
        clip: true

        // Same-colour neck bridging the few px of spatial overshoot so the
        // card never shows a gap against the bar.
        Rectangle {
            x: 0
            y: 0
            width: pop.cardW
            height: Math.max(0, card.y)
            color: Theme.bg
            visible: height > 0
        }

        AttachedPanel {
            id: card

            x: 0
            y: pop.cardY
            width: pop.cardW
            height: pop.cardH
            radius: 22
            shoulder: pop.shoulder
            fillColor: Theme.bg
            borderWidth: 1
            borderColor: Theme.alpha(Theme.cardTop, 0.85)
            // Caelestia wrapper: opacity = 1 - offsetScale = progress
            opacity: Math.max(0, Math.min(1, life.progress))

            Column {
                id: body
                x: 16
                y: 14
                width: card.bodyWidth - 32
                spacing: 8
            }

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
        }
    }
}
