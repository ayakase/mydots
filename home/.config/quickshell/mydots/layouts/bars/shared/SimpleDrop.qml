// SimpleDrop.qml — lightweight dropdown panel for bars without a merged blob
// (e.g. floating pills). No SDF shader, no morph/handoff physics; just a
// rounded card that fades/slides below the bar, while sharing the same
// Panels/Hover lifecycle as BandDrop.
import QtQuick
import QtQuick.Effects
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
    property real panelGap: 8
    property color fillColor: Theme.bg
    property color borderColor: Theme.line
    property real panelRadius: 24

    property real anchorX: 0
    property real anchorW: 0
    property real contentHeight: 80

    default property alias content: body.data

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias progress: life.progress

    readonly property real targetW: pop.panelWidth
    readonly property real targetH: Math.max(80, pop.contentHeight + 32)
    readonly property real panelX: {
        const cx = pop.anchorX + pop.anchorW / 2
        const maxX = Math.max(8, pop.width - pop.targetW - 8)
        return Math.round(Math.max(8, Math.min(maxX, cx - pop.targetW / 2)))
    }
    readonly property real panelY: pop.barBottom + pop.panelGap

    // Geometry names kept compatible with BarScaffold's mask/active-drop code.
    readonly property real blobX: pop.panelX
    readonly property real blobY: pop.panelY
    readonly property real blobW: pop.targetW
    readonly property real blobH: pop.targetH
    readonly property bool blobVisible: life.shown && life.progress > 0.001

    function refreshAnchor() {
        if (!pop.anchorItem) return
        const q = pop.anchorItem.mapToItem(pop, 0, 0)
        pop.anchorX = q.x
        pop.anchorW = pop.anchorItem.width
    }

    SurfaceState {
        id: life
        openDuration: Motion.expressiveDefaultSpatial
        closeDuration: Motion.expressiveFastSpatial
        openEasing: Motion.spatialSpline
        closeEasing: Motion.spatialSpline
        openCurve: Motion.spatialCurve
        closeCurve: Motion.emphasizedCurve
        onClosed: Panels.endClose(pop.panelId)
    }

    Connections {
        target: Panels
        function onActiveChanged() {
            hoverClose.stop()
            if (Panels.active === pop.panelId) {
                Panels.cancelClose(pop.panelId)
                pop.refreshAnchor()
                life.show()
            } else if (life.open || life.shown) {
                Panels.beginClose(pop.panelId)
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

    Item {
        id: hitArea

        x: pop.panelX
        y: pop.panelY
        width: pop.targetW
        height: pop.targetH
        visible: life.shown
        opacity: Math.max(0, Math.min(1, life.progress))
        transformOrigin: Item.Top
        scale: 0.965 + 0.035 * life.progress
        transform: Translate { y: -6 * (1 - Math.min(1, life.progress)) }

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

        Rectangle {
            anchors.fill: parent
            radius: pop.panelRadius
            color: pop.fillColor
            border.width: 1
            border.color: pop.borderColor
            antialiasing: true
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#000000"
                shadowOpacity: 0.55
                shadowBlur: 0.7
                shadowVerticalOffset: 8
                blurMax: 32
            }
        }

        Column {
            id: body

            x: 16
            y: 14
            width: pop.targetW - 32
            spacing: 8
        }
    }

    onContentHeightChanged: Qt.callLater(pop.syncHeight)

    function syncHeight() {
        // contentHeight is bound by the host to body.implicitHeight
    }

    Component.onCompleted: {
        Panels.registerDrop(pop.panelId, pop)
        pop.refreshAnchor()
        if (Panels.active === pop.panelId) life.show()
    }
    Component.onDestruction: Panels.unregisterDrop(pop.panelId, pop)
    onAnchorItemChanged: refreshAnchor()
}
