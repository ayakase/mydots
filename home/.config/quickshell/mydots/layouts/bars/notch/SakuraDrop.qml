// SakuraDrop.qml — soft washi card that drops out from under the sakura bar
// with a gentle overshoot. Its top edge meets the hanging bar notches and its
// corners use the shared ordinary convex rounding (AttachedPanel shoulder 0,
// since the notch bar has no continuous bottom edge to flare into). Kept
// mapped; only the card captures input.
// SurfaceState owns the open/close transition so a quick reopen reverses the
// close from its current progress instead of snapping.
import QtQuick
import Quickshell
import Quickshell.Wayland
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
    property real barBottom: 36
    readonly property real shoulder: 0
    readonly property real cardW: pop.panelWidth + pop.shoulder * 2

    readonly property real cardH: Math.max(80, body.implicitHeight + 36)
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
        openDuration: Motion.slow
        closeDuration: Motion.fast
        openEasing: Motion.overshoot
        closeEasing: Motion.exit
        openOvershoot: 1.25
        onClosed: Panels.endClose(pop.panelId)
    }

    Item {
        id: maskItem
        x: card.x
        y: card.y
        width: life.open ? card.width : 0
        height: life.open ? card.height : 0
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

    AttachedPanel {
        id: card

        x: 0
        y: pop.barBottom
        width: pop.cardW
        height: pop.cardH
        radius: 22
        shoulder: pop.shoulder
        fillColor: Theme.bg
        borderWidth: 1
        borderColor: Theme.accentSoft
        opacity: Math.min(1, life.progress)
        scale: 0.9 + 0.1 * life.progress
        transformOrigin: Item.Top

        Column {
            id: body
            x: 18
            y: 16
            width: card.bodyWidth - 36
            spacing: 8
            opacity: Motion.phase(life.progress, 0.35, 1)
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
