// SakuraDrop.qml — soft washi card that drops out from under the sakura bar
// with a gentle overshoot. Kept mapped; only the card captures input.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../core"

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

    readonly property real cardH: Math.max(80, body.implicitHeight + 36)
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
    implicitHeight: Theme.barHeight + 6 + pop.cardH + 12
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
        y: Theme.barHeight + 2
        width: pop.panelWidth
        height: pop.cardH
        radius: 22
        clip: true
        color: Theme.bg
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.cardTop }
            GradientStop { position: 1.0; color: Theme.cardBottom }
        }
        border.width: 1
        border.color: Theme.accentSoft
        opacity: pop.open ? 1 : 0
        scale: pop.open ? 1 : 0.9
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation { duration: pop.open ? 180 : 120; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation {
                duration: pop.open ? 260 : 120
                easing.type: pop.open ? Easing.OutBack : Easing.OutCubic
                easing.overshoot: 1.25
            }
        }

        // faint blossom watermark
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.top: parent.top
            anchors.topMargin: 4
            text: "❀"
            color: Theme.accent
            opacity: 0.16
            font.family: Theme.font
            font.pixelSize: 34
        }

        Column {
            id: body
            x: 18
            y: 16
            width: card.width - 36
            spacing: 8
            opacity: pop.open ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        HoverHandler {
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
