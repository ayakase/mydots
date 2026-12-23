// AttachedPanel.qml — dropdown card that grows smoothly out of a top bar.
//
// With `shoulder > 0` (continuous bars: scoop, glass) the card meets the bar
// across its full top edge, then its sides flare inward through smooth
// shoulders to the narrower body below. There is no square corner and no
// inward-cut scoop: material is added at the top corners so the card and bar
// read as one piece.
//
// With `shoulder: 0` (segmented bars such as notch, where there is no
// continuous bar edge to flare against) the card falls back to ordinary
// convex rounding on all four corners; its top edge stays narrower than the
// body so nothing pokes outside the hanging bar pods.
//
// In both modes the lower corners keep normal convex rounding and the
// straight top edge is left unstroked so the fill merges with the bar; the
// side borders finish tangent to that edge.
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
    property real radius: 22      // convex rounding on lower (or all) corners
    property real shoulder: 18    // flare where the card meets a continuous bar

    // sizes clamped so small panels and mid-morph sizes stay valid
    readonly property real _sh: Math.max(0, Math.min(root.shoulder, root.width / 2, root.height / 2))
    readonly property real _bodyW: Math.max(0, root.width - 2 * root._sh)
    readonly property real _r: Math.max(0, Math.min(root.radius,
        (root._sh > 0 ? root._bodyW : root.width) / 2,
        root._sh > 0 ? Math.max(0, root.height - root._sh) : root.height / 2))
    readonly property real _b: root.borderWidth > 0 ? root.borderWidth / 2 : 0
    readonly property real _k: 0.5522847498
    // width available to content inside the body (excluding flared shoulders)
    readonly property real bodyWidth: root._bodyW
    // Qt Quick Shapes does not refresh a path's paint colours if they changed
    // while the Shape was hidden. A sub-pixel geometry nudge when the card
    // becomes visible marks the Shape dirty so it is rebuilt with live tokens.
    readonly property real _nudge: root.opacity > 0 ? 0.001 : 0

    // ── attached / flared mode (continuous bars) ───────────────────────
    Shape {
        anchors.fill: parent
        antialiasing: true
        visible: root._sh > 0

        // Solid body: full top edge at the bar, flared shoulders into the
        // narrower body, and normal rounded lower corners.
        ShapePath {
            id: fillPath

            fillColor: root.fillColor
            strokeWidth: 0

            readonly property real w: root.width
            readonly property real h: root.height
            readonly property real s: root._sh
            readonly property real r: root._r
            readonly property real k: root._k

            startX: root._nudge
            startY: 0

            // top edge: spans the whole width so it meets the bar everywhere
            PathLine { x: fillPath.w; y: 0 }
            // top-right shoulder: horizontal at the bar, vertical at the body
            PathCubic {
                control1X: fillPath.w - fillPath.k * fillPath.s
                control1Y: 0
                control2X: fillPath.w - fillPath.s
                control2Y: fillPath.s - fillPath.k * fillPath.s
                x: fillPath.w - fillPath.s
                y: fillPath.s
            }
            // right body edge
            PathLine { x: fillPath.w - fillPath.s; y: fillPath.h - fillPath.r }
            // bottom-right convex corner
            PathCubic {
                control1X: fillPath.w - fillPath.s
                control1Y: fillPath.h - fillPath.r + fillPath.k * fillPath.r
                control2X: fillPath.w - fillPath.s - fillPath.r + fillPath.k * fillPath.r
                control2Y: fillPath.h
                x: fillPath.w - fillPath.s - fillPath.r
                y: fillPath.h
            }
            // bottom edge
            PathLine { x: fillPath.s + fillPath.r; y: fillPath.h }
            // bottom-left convex corner
            PathCubic {
                control1X: fillPath.s + fillPath.r - fillPath.k * fillPath.r
                control1Y: fillPath.h
                control2X: fillPath.s
                control2Y: fillPath.h - fillPath.r + fillPath.k * fillPath.r
                x: fillPath.s
                y: fillPath.h - fillPath.r
            }
            // left body edge
            PathLine { x: fillPath.s; y: fillPath.s }
            // top-left shoulder: vertical at the body, horizontal at the bar
            PathCubic {
                control1X: fillPath.s
                control1Y: fillPath.s - fillPath.k * fillPath.s
                control2X: fillPath.k * fillPath.s
                control2Y: 0
                x: 0
                y: 0
            }
        }

        // Border: starts at the right shoulder tangent point, wraps the
        // flared shoulders, body sides and rounded bottom. The straight top
        // edge stays unstroked so the fill merges into the bar.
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
            readonly property real s: root._sh
            readonly property real r: root._r
            readonly property real k: root._k

            startX: strokePath.w + root._nudge
            startY: strokePath.b

            // top-right shoulder
            PathCubic {
                control1X: strokePath.w - strokePath.k * strokePath.s
                control1Y: strokePath.b
                control2X: strokePath.w - strokePath.s
                control2Y: strokePath.b + strokePath.s - strokePath.k * strokePath.s
                x: strokePath.w - strokePath.s
                y: strokePath.b + strokePath.s
            }
            // right body edge
            PathLine { x: strokePath.w - strokePath.s; y: strokePath.h - strokePath.r }
            // bottom-right convex corner
            PathCubic {
                control1X: strokePath.w - strokePath.s
                control1Y: strokePath.h - strokePath.r + strokePath.k * strokePath.r
                control2X: strokePath.w - strokePath.s - strokePath.r + strokePath.k * strokePath.r
                control2Y: strokePath.h
                x: strokePath.w - strokePath.s - strokePath.r
                y: strokePath.h
            }
            // bottom edge
            PathLine { x: strokePath.b + strokePath.s + strokePath.r; y: strokePath.h }
            // bottom-left convex corner
            PathCubic {
                control1X: strokePath.b + strokePath.s + strokePath.r - strokePath.k * strokePath.r
                control1Y: strokePath.h
                control2X: strokePath.b + strokePath.s
                control2Y: strokePath.h - strokePath.r + strokePath.k * strokePath.r
                x: strokePath.b + strokePath.s
                y: strokePath.h - strokePath.r
            }
            // left body edge
            PathLine { x: strokePath.b + strokePath.s; y: strokePath.b + strokePath.s }
            // top-left shoulder
            PathCubic {
                control1X: strokePath.b + strokePath.s
                control1Y: strokePath.b + strokePath.s - strokePath.k * strokePath.s
                control2X: strokePath.b + strokePath.k * strokePath.s
                control2Y: strokePath.b
                x: strokePath.b
                y: strokePath.b
            }
        }
    }

    // ── rounded mode (segmented bars; shoulder: 0) ─────────────────────
    Shape {
        anchors.fill: parent
        antialiasing: true
        visible: root._sh <= 0

        // Solid body: normal rounded rectangle.
        ShapePath {
            id: roundFillPath

            fillColor: root.fillColor
            strokeWidth: 0

            readonly property real w: root.width
            readonly property real h: root.height
            readonly property real r: root._r
            readonly property real k: root._k

            startX: roundFillPath.r + root._nudge
            startY: 0

            // top edge
            PathLine { x: roundFillPath.w - roundFillPath.r; y: 0 }
            // top-right convex corner
            PathCubic {
                control1X: roundFillPath.w - roundFillPath.r + roundFillPath.k * roundFillPath.r
                control1Y: 0
                control2X: roundFillPath.w
                control2Y: roundFillPath.r - roundFillPath.k * roundFillPath.r
                x: roundFillPath.w
                y: roundFillPath.r
            }
            // right edge
            PathLine { x: roundFillPath.w; y: roundFillPath.h - roundFillPath.r }
            // bottom-right convex corner
            PathCubic {
                control1X: roundFillPath.w
                control1Y: roundFillPath.h - roundFillPath.r + roundFillPath.k * roundFillPath.r
                control2X: roundFillPath.w - roundFillPath.r + roundFillPath.k * roundFillPath.r
                control2Y: roundFillPath.h
                x: roundFillPath.w - roundFillPath.r
                y: roundFillPath.h
            }
            // bottom edge
            PathLine { x: roundFillPath.r; y: roundFillPath.h }
            // bottom-left convex corner
            PathCubic {
                control1X: roundFillPath.r - roundFillPath.k * roundFillPath.r
                control1Y: roundFillPath.h
                control2X: 0
                control2Y: roundFillPath.h - roundFillPath.r + roundFillPath.k * roundFillPath.r
                x: 0
                y: roundFillPath.h - roundFillPath.r
            }
            // left edge
            PathLine { x: 0; y: roundFillPath.r }
            // top-left convex corner
            PathCubic {
                control1X: 0
                control1Y: roundFillPath.r - roundFillPath.k * roundFillPath.r
                control2X: roundFillPath.r - roundFillPath.k * roundFillPath.r
                control2Y: 0
                x: roundFillPath.r
                y: 0
            }
        }

        // Border: upper side curves, sides and bottom; top edge unstroked.
        ShapePath {
            id: roundStrokePath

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

            startX: roundStrokePath.w - roundStrokePath.r + root._nudge
            startY: roundStrokePath.b

            // top-right convex corner
            PathCubic {
                control1X: roundStrokePath.w - roundStrokePath.r + roundStrokePath.k * roundStrokePath.r
                control1Y: roundStrokePath.b
                control2X: roundStrokePath.w
                control2Y: roundStrokePath.b + roundStrokePath.r - roundStrokePath.k * roundStrokePath.r
                x: roundStrokePath.w
                y: roundStrokePath.b + roundStrokePath.r
            }
            // right edge
            PathLine { x: roundStrokePath.w; y: roundStrokePath.h - roundStrokePath.r }
            // bottom-right convex corner
            PathCubic {
                control1X: roundStrokePath.w
                control1Y: roundStrokePath.h - roundStrokePath.r + roundStrokePath.k * roundStrokePath.r
                control2X: roundStrokePath.w - roundStrokePath.r + roundStrokePath.k * roundStrokePath.r
                control2Y: roundStrokePath.h
                x: roundStrokePath.w - roundStrokePath.r
                y: roundStrokePath.h
            }
            // bottom edge
            PathLine { x: roundStrokePath.b + roundStrokePath.r; y: roundStrokePath.h }
            // bottom-left convex corner
            PathCubic {
                control1X: roundStrokePath.b + roundStrokePath.r - roundStrokePath.k * roundStrokePath.r
                control1Y: roundStrokePath.h
                control2X: roundStrokePath.b
                control2Y: roundStrokePath.h - roundStrokePath.r + roundStrokePath.k * roundStrokePath.r
                x: roundStrokePath.b
                y: roundStrokePath.h - roundStrokePath.r
            }
            // left edge
            PathLine { x: roundStrokePath.b; y: roundStrokePath.b + roundStrokePath.r }
            // top-left convex corner
            PathCubic {
                control1X: roundStrokePath.b
                control1Y: roundStrokePath.b + roundStrokePath.r - roundStrokePath.k * roundStrokePath.r
                control2X: roundStrokePath.b + roundStrokePath.r - roundStrokePath.k * roundStrokePath.r
                control2Y: roundStrokePath.b
                x: roundStrokePath.b + roundStrokePath.r
                y: roundStrokePath.b
            }
        }
    }

    Item {
        id: content
        x: root._sh
        y: 0
        width: root.bodyWidth
        height: root.height
        clip: true
    }
}
