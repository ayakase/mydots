// MorphPanel.qml — a bar pill that stretches into a panel.
//
// Two modes:
//   showTab: true   the block includes the pill row; its text must mirror the pill
//   showTab: false  the bar pill stays visible and the block grows out from under it
//
// Either way the block first grows downward at the pill's width, then the grown
// part widens symmetrically around the pill. One continuous shape, one shared
// animation for every panel.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "."
import "../../../core"

PanelWindow {
    id: pop

    required property ShellScreen targetScreen
    property string panelId: ""
    property Item anchorItem
    property real anchorOriginX: 0
    property real anchorOriginY: 0
    property string compactText: ""
    property color compactColor: Theme.fg
    property bool showTab: true
    // true: draw compactText; false: draw the tabContent items instead
    property bool tabText: true
    property real tabSpacing: 8

    default property alias content: body.data
    property alias tabContent: tabRow.data

    property bool open: false
    property bool revealed: false

    signal tabWheeled(int delta)
    signal tabClicked()

    property int panelWidth: 470
    // small stem between the pill and the panel so the panel does not sit
    // right on top of the neighbouring pills
    property real dropGap: 10

    readonly property real contentHeight: body.implicitHeight
    property real panelHeight: Math.max(120, pop.contentHeight + (pop.showTab ? 66 + pop.dropGap : 28))

    readonly property real pillWidth: pop.anchorItem ? pop.anchorItem.width : 164
    readonly property real pillHeight: pop.anchorItem ? pop.anchorItem.height : 38

    // pill geometry in screen coordinates. mapToItem is not reactive, so the
    // position is refreshed while the panel is visible.
    property real pillX: 0
    property real pillY: 0

    readonly property real pillCentreX: pop.pillX + pop.pillWidth / 2

    // Alignment: a pill near an edge gets a flat panel edge on that side, so
    // the panel starts exactly at the pill and only grows away from the edge.
    readonly property string alignMode: {
        const centred = pop.pillCentreX - pop.panelWidth / 2
        if (centred < 8) return "left"
        if (centred + pop.panelWidth > pop.targetScreen.width - 8) return "right"
        return "center"
    }

    readonly property real winX: Math.round(
        pop.alignMode === "left"
            ? Math.min(pop.pillX, pop.targetScreen.width - pop.panelWidth)
            : pop.alignMode === "right"
                ? Math.max(0, pop.pillX + pop.pillWidth - pop.panelWidth)
                : Math.max(0, Math.min(pop.targetScreen.width - pop.panelWidth,
                                       pop.pillCentreX - pop.panelWidth / 2)))

    // the block always stays inside the layer surface: no clipped "chunk"
    readonly property real blockLeft:
        pop.alignMode === "left" ? pop.winX
        : pop.alignMode === "right" ? pop.winX + pop.panelWidth - pop.blockWidth
        : Math.max(pop.winX, Math.min(pop.winX + pop.panelWidth - pop.blockWidth,
                                      pop.pillCentreX - pop.blockWidth / 2))

    // 0..1
    property real sideways: 0   // width of the grown part
    property real upward: 0     // height of the grown part

    readonly property real blockWidth: pop.pillWidth + (pop.panelWidth - pop.pillWidth) * pop.sideways
    // pill + growing stem + growing body
    readonly property real tabPart: pop.showTab ? pop.pillHeight + pop.dropGap * pop.upward : 0
    readonly property real bodyPart: (pop.panelHeight - (pop.showTab ? pop.pillHeight + pop.dropGap : 0)) * pop.upward
    readonly property real blockHeight: pop.tabPart + pop.bodyPart
    readonly property real shoulderY: pop.tabPart
    readonly property real blockX: Math.max(0, Math.min(
        pop.panelWidth - pop.blockWidth,
        pop.blockLeft - pop.winX))

    // where the pill row sits inside the block: always exactly over the pill
    readonly property real tabX: pop.pillX - pop.blockLeft

    screen: pop.targetScreen
    anchors.top: true
    anchors.left: true
    margins.top: pop.pillY
    margins.left: pop.winX

    implicitWidth: pop.panelWidth
    implicitHeight: (pop.showTab ? 0 : pop.pillHeight) + pop.panelHeight

    color: "transparent"
    // kept mapped at all times: the tab doubles as the pill, so opening never
    // remaps the surface (that remap was the little flash at the joint)
    visible: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-morph"

    // only the visible block takes pointer input; the rest passes through
    mask: Region {
        intersection: Intersection.Combine
        Region { item: maskTab }
        Region { item: maskBody }
    }

    Connections {
        target: Panels
        function onActiveChanged() {
            if (Panels.active === pop.panelId) {
                if (!pop.open && pop.upward === 0 && pop.sideways === 0) pop.showPopover()
            } else {
                pop.hidePopover()
            }
        }
    }

    function refreshAnchor() {
        if (!pop.anchorItem) return
        const q = pop.anchorItem.mapToItem(null, 0, 0)
        pop.pillX = q.x + pop.anchorOriginX
        pop.pillY = q.y + pop.anchorOriginY
    }

    Component.onCompleted: refreshAnchor()
    onAnchorItemChanged: refreshAnchor()

    SequentialAnimation {
        id: openAnim

        // 1. stretch down, pill width untouched
        NumberAnimation {
            target: pop
            property: "upward"
            to: 1
            duration: 180
            easing.type: Easing.OutCubic
        }
        // 2. the grown part widens around the pill
        NumberAnimation {
            target: pop
            property: "sideways"
            to: 1
            duration: 160
            easing.type: Easing.OutCubic
        }
        onFinished: pop.revealed = true
    }

    SequentialAnimation {
        id: closeAnim

        NumberAnimation {
            target: pop
            property: "sideways"
            to: 0
            duration: 110
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: pop
            property: "upward"
            to: 0
            duration: 120
            easing.type: Easing.InCubic
        }
        onFinished: pop.revealed = false
    }

    function showPopover() {
        pop.refreshAnchor()
        openAnim.stop()
        closeAnim.stop()
        pop.revealed = false
        pop.sideways = 0
        pop.upward = 0
        pop.open = false
        startTimer.restart()
    }

    function hidePopover() {
        if (!pop.open && pop.upward === 0 && pop.sideways === 0) return
        openAnim.stop()
        startTimer.stop()
        pop.revealed = false
        pop.open = false
        closeAnim.restart()
    }

    function toggle() {
        Panels.toggle(pop.panelId)
    }

    // Let the layer surface map before the growth starts. During this pause the
    // block is pixel-identical to the pill, so a slow map never shows a jump.
    Timer {
        id: startTimer
        interval: 16
        onTriggered: {
            pop.open = true
            openAnim.restart()
        }
    }

    // keep the block glued to the pill while the bar re-lays itself out
    Timer {
        interval: 150
        repeat: true
        running: true
        onTriggered: pop.refreshAnchor()
    }

    // ── the block ───────────────────────────────────────────────────
    Item {
        id: block

        clip: true

        x: pop.blockX
        y: pop.showTab ? 0 : pop.pillHeight
        width: pop.blockWidth
        height: pop.blockHeight

        readonly property real tabX: pop.tabX
        readonly property real r: 14
        readonly property real rsRight: Math.max(0.1, Math.min(14, block.width - tabX - pop.pillWidth))
        readonly property real rsLeft: Math.max(0.05, Math.min(14, tabX))
        readonly property real h: pop.shoulderY

        // input mask follows the T, not the bounding box, so the bar next to
        // the tab stays hoverable while a panel is open
        Item {
            id: maskTab
            x: block.tabX
            y: 0
            width: pop.pillWidth
            height: Math.max(0, pop.shoulderY)
        }

        Item {
            id: maskBody
            x: 0
            y: pop.shoulderY
            width: block.width
            height: Math.max(0, block.height - pop.shoulderY)
        }

        // plain rounded rectangle, used when the bar pill is the header
        Shape {
            anchors.fill: parent
            visible: !pop.showTab

            ShapePath {
                fillColor: Theme.bg
                strokeWidth: 0
                startX: block.r
                startY: 0

                PathLine { x: block.width - block.r; y: 0 }
                PathArc { x: block.width; y: block.r; radiusX: block.r; radiusY: block.r }
                PathLine { x: block.width; y: block.height - block.r }
                PathArc { x: block.width - block.r; y: block.height; radiusX: block.r; radiusY: block.r }
                PathLine { x: block.r; y: block.height }
                PathArc { x: 0; y: block.height - block.r; radiusX: block.r; radiusY: block.r }
                PathLine { x: 0; y: block.r }
                PathArc { x: block.r; y: 0; radiusX: block.r; radiusY: block.r }
            }
        }

        // tab on top (the pill itself), panel below
        Shape {
            anchors.fill: parent
            visible: pop.showTab

            ShapePath {
                fillColor: Theme.bg
                strokeWidth: 0

                startX: block.tabX + block.r
                startY: 0

                // top edge of the pill
                PathLine {
                    x: block.tabX + pop.pillWidth - block.r
                    y: 0
                }
                PathArc {
                    x: block.tabX + pop.pillWidth
                    y: block.r
                    radiusX: block.r
                    radiusY: block.r
                }
                // right side of the pill down to the shoulder
                PathLine {
                    x: block.tabX + pop.pillWidth
                    y: block.h
                }
                // shoulder out to the right edge, corner eased off
                PathLine {
                    x: block.width - block.rsRight
                    y: block.h
                }
                PathArc {
                    x: block.width
                    y: block.h + block.rsRight
                    radiusX: block.rsRight
                    radiusY: block.rsRight
                }
                // right side of the grown part
                PathLine {
                    x: block.width
                    y: block.height - block.r
                }
                PathArc {
                    x: block.width - block.r
                    y: block.height
                    radiusX: block.r
                    radiusY: block.r
                }
                // bottom edge
                PathLine {
                    x: block.r
                    y: block.height
                }
                PathArc {
                    x: 0
                    y: block.height - block.r
                    radiusX: block.r
                    radiusY: block.r
                }
                // left side of the grown part
                PathLine {
                    x: 0
                    y: block.h + block.rsLeft
                }
                PathArc {
                    x: block.rsLeft
                    y: block.h
                    radiusX: block.rsLeft
                    radiusY: block.rsLeft
                }
                // shoulder back to the pill
                PathLine {
                    x: block.tabX
                    y: block.h
                }
                // left side of the pill
                PathLine {
                    x: block.tabX
                    y: block.r
                }
                PathArc {
                    x: block.tabX + block.r
                    y: 0
                    radiusX: block.r
                    radiusY: block.r
                }
            }
        }

        // pill row content, mirrored from the bar pill
        RowLayout {
            id: tabRow

            visible: pop.showTab && !pop.tabText
            x: block.tabX + (pop.pillWidth - width) / 2
            y: (pop.pillHeight - height) / 2
            width: implicitWidth
            height: implicitHeight
            spacing: pop.tabSpacing
        }

        // pill row — text only (single-widget pills)
        Text {
            visible: pop.showTab && pop.tabText
            x: block.tabX
            y: 0
            width: pop.pillWidth
            height: pop.pillHeight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: pop.compactText
            color: pop.compactColor
            font.family: Theme.font
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        // detail content, under the pill row
        Column {
            id: body

            x: 18
            y: pop.shoulderY + 10
            width: Math.max(0, block.width - 36)
            height: Math.max(0, block.height - pop.shoulderY - 28)
            spacing: 8
            opacity: pop.revealed ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                    easing.type: Easing.OutCubic
                }
            }
        }

        // hover opens, leaving closes; clicking the pill keeps its own action
        HoverHandler {
            onHoveredChanged: {
                if (hovered) {
                    hoverClose.stop()
                    hoverOpen.restart()
                } else {
                    hoverOpen.stop()
                    hoverClose.restart()
                }
            }
        }

        MouseArea {
            visible: pop.showTab
            x: block.tabX
            y: 0
            width: pop.pillWidth
            height: pop.pillHeight
            enabled: pop.showTab
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!pop.open) Panels.open(pop.panelId)
                pop.tabClicked()
            }
            onWheel: (wheel) => pop.tabWheeled(wheel.angleDelta.y)
        }

        Timer {
            id: hoverOpen
            interval: 80
            onTriggered: Panels.open(pop.panelId)
        }

        Timer {
            id: hoverClose
            interval: 280
            // only close what this block opened; a stale timer from the pill we
            // just left must not close the panel we just hovered
            onTriggered: {
                if (Panels.active === pop.panelId) Panels.close()
            }
        }
    }
}
