// AttachedPanel.qml — dropdown card that hangs flush from the top bar.
//
// The card's top edge sits directly under the bar and its upper corners are
// ordinary convex rounded corners, so the silhouette flows off the bar's
// bottom edge and curves smoothly into the card's sides. No square junction,
// no inward scoops. The lower corners use the same normal rounding. The top
// straight edge is left unstroked so the fill merges with the bar; the side
// borders start at the tangent points and wrap the rest of the card.
//
// All curves are explicit cubic Beziers (k = 0.55228475 * radius, the usual
// quarter-circle approximation) so direction is unambiguous and stays
// resolution independent at any panel size.
import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: root

    default property alias contentData: content.data

    property color fillColor: Theme.bg
    property color borderColor: Theme.line
    property real borderWidth: 1
    property real radius: 22      // convex rounding on all four corners

    // radius clamped so small panels and mid-morph sizes stay valid
    readonly property real _r: Math.max(0, Math.min(root.radius, root.width / 2, root.height / 2))
    readonly property real _b: root.borderWidth > 0 ? root.borderWidth / 2 : 0
    readonly property real _k: 0.5522847498
    // Qt Quick Shapes does not refresh a path's paint colours if they changed
    // while the Shape was hidden. A sub-pixel geometry nudge when the card
    // becomes visible marks the Shape dirty so it is rebuilt with live tokens.
    readonly property real _nudge: root.opacity > 0 ? 0.001 : 0

    Shape {
        anchors.fill: parent
        antialiasing: true

        // Solid body: full closed rounded-rectangle outline.
        ShapePath {
            id: fillPath

            fillColor: root.fillColor
            strokeWidth: 0

            readonly property real w: root.width
            readonly property real h: root.height
            readonly property real r: root._r
            readonly property real k: root._k

            startX: fillPath.r + root._nudge
            startY: 0

            // top edge
            PathLine { x: fillPath.w - fillPath.r; y: 0 }
            // top-right convex corner
            PathCubic {
                control1X: fillPath.w - fillPath.r + fillPath.k * fillPath.r
                control1Y: 0
                control2X: fillPath.w
                control2Y: fillPath.r - fillPath.k * fillPath.r
                x: fillPath.w
                y: fillPath.r
            }
            // right edge
            PathLine { x: fillPath.w; y: fillPath.h - fillPath.r }
            // bottom-right convex corner
            PathCubic {
                control1X: fillPath.w
                control1Y: fillPath.h - fillPath.r + fillPath.k * fillPath.r
                control2X: fillPath.w - fillPath.r + fillPath.k * fillPath.r
                control2Y: fillPath.h
                x: fillPath.w - fillPath.r
                y: fillPath.h
            }
            // bottom edge
            PathLine { x: fillPath.r; y: fillPath.h }
            // bottom-left convex corner
            PathCubic {
                control1X: fillPath.r - fillPath.k * fillPath.r
                control1Y: fillPath.h
                control2X: 0
                control2Y: fillPath.h - fillPath.r + fillPath.k * fillPath.r
                x: 0
                y: fillPath.h - fillPath.r
            }
            // left edge
            PathLine { x: 0; y: fillPath.r }
            // top-left convex corner
            PathCubic {
                control1X: 0
                control1Y: fillPath.r - fillPath.k * fillPath.r
                control2X: fillPath.r - fillPath.k * fillPath.r
                control2Y: 0
                x: fillPath.r
                y: 0
            }
        }

        // Border: wraps the upper side curves, both sides and the bottom.
        // The straight top edge stays unstroked so the card merges into the
        // bar's bottom edge; both ends finish tangent to that edge.
        ShapePath {
            id: strokePath

            fillColor: "transparent"
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            strokeWidth: root.borderWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            readonly property real b: root._b
            readonly property real w: root.width - root._b
            readonly property real h: root.height - root._b
            readonly property real r: root._r
            readonly property real k: root._k

            startX: strokePath.w - strokePath.r + root._nudge
            startY: strokePath.b

            // top-right convex corner
            PathCubic {
                control1X: strokePath.w - strokePath.r + strokePath.k * strokePath.r
                control1Y: strokePath.b
                control2X: strokePath.w
                control2Y: strokePath.b + strokePath.r - strokePath.k * strokePath.r
                x: strokePath.w
                y: strokePath.b + strokePath.r
            }
            // right edge
            PathLine { x: strokePath.w; y: strokePath.h - strokePath.r }
            // bottom-right convex corner
            PathCubic {
                control1X: strokePath.w
                control1Y: strokePath.h - strokePath.r + strokePath.k * strokePath.r
                control2X: strokePath.w - strokePath.r + strokePath.k * strokePath.r
                control2Y: strokePath.h
                x: strokePath.w - strokePath.r
                y: strokePath.h
            }
            // bottom edge
            PathLine { x: strokePath.b + strokePath.r; y: strokePath.h }
            // bottom-left convex corner
            PathCubic {
                control1X: strokePath.b + strokePath.r - strokePath.k * strokePath.r
                control1Y: strokePath.h
                control2X: strokePath.b
                control2Y: strokePath.h - strokePath.r + strokePath.k * strokePath.r
                x: strokePath.b
                y: strokePath.h - strokePath.r
            }
            // left edge
            PathLine { x: strokePath.b; y: strokePath.b + strokePath.r }
            // top-left convex corner
            PathCubic {
                control1X: strokePath.b
                control1Y: strokePath.b + strokePath.r - strokePath.k * strokePath.r
                control2X: strokePath.b + strokePath.r - strokePath.k * strokePath.r
                control2Y: strokePath.b
                x: strokePath.b + strokePath.r
                y: strokePath.b
            }
        }
    }

    Item {
        id: content
        anchors.fill: parent
        clip: true
    }
}
