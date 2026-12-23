// ScoopPanel.qml — panel body that joins the top bar with concave cutouts.
//
// The panel's top edge sits flush under the bar. Its two upper corners are
// scooped inward as quarter-circle cutouts (inverted corners), so the panel
// flares out smoothly from the bar instead of having ordinary convex top
// corners. The lower corners keep the normal rounded treatment. The top edge
// itself is not stroked: the bar draws that seam, and the side borders flow
// out of the bar through the scoops.
//
// All curves are explicit cubic Beziers (k = 0.55228475 * radius, the usual
// quarter-circle approximation) so the cutout direction is unambiguous and
// stays resolution independent at any panel size.
import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: root

    default property alias contentData: content.data

    property color fillColor: Theme.bg
    property color borderColor: Theme.line
    property real borderWidth: 1
    property real radius: 22      // normal rounded bottom corners
    property real scoop: 18       // concave top-corner cutouts

    // radii clamped so small panels and mid-morph sizes stay valid
    readonly property real _r: Math.max(0, Math.min(root.radius, root.width / 2, root.height / 2))
    readonly property real _s: Math.max(0, Math.min(root.scoop, root.width / 2, root.height / 2))
    readonly property real _b: root.borderWidth > 0 ? root.borderWidth / 2 : 0
    readonly property real _k: 0.5522847498
    // Qt Quick Shapes does not refresh a path's paint colours if they changed
    // while the Shape was hidden. A sub-pixel geometry nudge when the card
    // becomes visible marks the Shape dirty so it is rebuilt with live tokens.
    readonly property real _nudge: root.opacity > 0 ? 0.001 : 0

    Shape {
        anchors.fill: parent
        antialiasing: true

        // Solid body: full closed outline including the scooped top corners.
        ShapePath {
            id: fillPath

            fillColor: root.fillColor
            strokeWidth: 0

            readonly property real w: root.width
            readonly property real h: root.height
            readonly property real r: root._r
            readonly property real s: root._s
            readonly property real k: root._k

            startX: fillPath.s + root._nudge
            startY: 0

            // top edge
            PathLine { x: fillPath.w - fillPath.s; y: 0 }
            // top-right concave cutout: left of corner -> down along right edge
            PathCubic {
                control1X: fillPath.w - fillPath.s
                control1Y: fillPath.k * fillPath.s
                control2X: fillPath.w - fillPath.k * fillPath.s
                control2Y: fillPath.s
                x: fillPath.w
                y: fillPath.s
            }
            // right edge
            PathLine { x: fillPath.w; y: fillPath.h - fillPath.r }
            // bottom-right normal convex corner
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
            // bottom-left normal convex corner
            PathCubic {
                control1X: fillPath.r - fillPath.k * fillPath.r
                control1Y: fillPath.h
                control2X: 0
                control2Y: fillPath.h - fillPath.r + fillPath.k * fillPath.r
                x: 0
                y: fillPath.h - fillPath.r
            }
            // left edge
            PathLine { x: 0; y: fillPath.s }
            // top-left concave cutout: down left edge -> top edge
            PathCubic {
                control1X: fillPath.k * fillPath.s
                control1Y: fillPath.s
                control2X: fillPath.s
                control2Y: fillPath.k * fillPath.s
                x: fillPath.s
                y: 0
            }
        }

        // Border: starts at the right scoop, wraps the sides and normal bottom
        // corners, ends at the left scoop. The top edge stays unstroked so it
        // merges into the bar underneath.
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
            readonly property real s: root._s
            readonly property real k: root._k

            startX: strokePath.w - strokePath.s + root._nudge
            startY: strokePath.b

            // top-right concave cutout
            PathCubic {
                control1X: strokePath.w - strokePath.s
                control1Y: strokePath.b + strokePath.k * strokePath.s
                control2X: strokePath.w - strokePath.k * strokePath.s
                control2Y: strokePath.b + strokePath.s
                x: strokePath.w
                y: strokePath.b + strokePath.s
            }
            // right edge
            PathLine { x: strokePath.w; y: strokePath.h - strokePath.r }
            // bottom-right normal convex corner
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
            // bottom-left normal convex corner
            PathCubic {
                control1X: strokePath.b + strokePath.r - strokePath.k * strokePath.r
                control1Y: strokePath.h
                control2X: strokePath.b
                control2Y: strokePath.h - strokePath.r + strokePath.k * strokePath.r
                x: strokePath.b
                y: strokePath.h - strokePath.r
            }
            // left edge
            PathLine { x: strokePath.b; y: strokePath.b + strokePath.s }
            // top-left concave cutout
            PathCubic {
                control1X: strokePath.b + strokePath.k * strokePath.s
                control1Y: strokePath.b + strokePath.s
                control2X: strokePath.b + strokePath.s
                control2Y: strokePath.b + strokePath.k * strokePath.s
                x: strokePath.b + strokePath.s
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
