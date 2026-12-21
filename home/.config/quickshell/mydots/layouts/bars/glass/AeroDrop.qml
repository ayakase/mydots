// AeroDrop.qml — glass dropdown panel anchored below the aero bar.
// Kept mapped at all times; only the card takes pointer input when open.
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
    property bool open: false

    default property alias content: body.data

    property real anchorX: 0
    property real anchorW: 0
    property real barBottom: 40

    readonly property real cardH: Math.max(80, body.implicitHeight + 32)
    readonly property real winX: {
        const cx = pop.anchorX + pop.anchorW / 2
        const maxX = Math.max(8, pop.targetScreen.width - pop.panelWidth - 8)
        return Math.round(Math.max(8, Math.min(maxX, cx - pop.panelWidth / 2)))
    }

    screen: pop.targetScreen
    anchors.top: true
    anchors.left: true
    margins.top: 0
    margins.left: pop.winX
    implicitWidth: pop.panelWidth
    implicitHeight: pop.barBottom + 8 + pop.cardH + 12
    color: "transparent"
    visible: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-morph"

    mask: Region { item: maskItem }

    Item {
        id: maskItem
        x: card.x
        y: card.y
        width: pop.open ? card.width : 0
        height: pop.open ? card.height : 0
    }

    function refreshAnchor() {
        if (!pop.anchorItem) return
        const q = pop.anchorItem.mapToItem(null, 0, 0)
        pop.anchorX = q.x
        pop.anchorW = pop.anchorItem.width
    }

    Component.onCompleted: refreshAnchor()
    onAnchorItemChanged: refreshAnchor()

    Connections {
        target: Panels
        function onActiveChanged() {
            if (Panels.active === pop.panelId) {
                pop.refreshAnchor()
                pop.open = true
            } else {
                pop.open = false
            }
        }
    }

    Timer {
        interval: 150
        repeat: true
        running: true
        onTriggered: pop.refreshAnchor()
    }

    Rectangle {
        id: card

        x: 0
        y: pop.barBottom + 6
        width: pop.panelWidth
        height: pop.cardH
        radius: 22
        clip: true
        color: Theme.bg
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
        }
        border.width: 1
        border.color: Theme.alpha(Theme.cardTop, 0.85)
        opacity: pop.open ? 1 : 0
        scale: pop.open ? 1 : 0.95
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation { duration: pop.open ? 180 : 120; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: pop.open ? 220 : 120; easing.type: Easing.OutCubic }
        }

        // glossy sheen across the top of the glass (same rounded shape as
        // the card so it can never paint into the corner cut-outs)
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            opacity: 0.6
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.90) }
                GradientStop { position: Math.min(1.0, 66 / Math.max(1, card.height - 2)); color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }

        Column {
            id: body
            x: 16
            y: 14
            width: card.width - 32
            spacing: 8
            opacity: pop.open ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        HoverHandler {
            id: cardHover
            enabled: pop.open
            onHoveredChanged: {
                Panels.hold = hovered
                if (hovered) hoverClose.stop()
                else hoverClose.restart()
            }
        }

        Timer {
            id: hoverClose
            interval: 280
            onTriggered: {
                if (Panels.active === pop.panelId && !Panels.hold) Panels.close()
            }
        }
    }
}
