// Motion.qml — shared motion tokens for every animated surface.
//
// Durations are the handful of beats used across the shell; easings are the
// QML Easing curve enums. Surfaces bind their visuals to a SurfaceState
// `progress` and let the primitive run the animation; these tokens only keep
// timing and curves consistent between surfaces.
pragma Singleton
import QtQuick
import Quickshell

QtObject {
    id: root

    // ── durations (ms) ────────────────────────────────────────────────
    readonly property int fast: 120      // small fades, hovers, quick exits
    readonly property int normal: 190    // cards, menus, popovers
    readonly property int slow: 280      // the control drawer, slide-ins

    // surface-specific beats (still in the fast..slow range)
    readonly property int card: 220      // card scale / opacity
    readonly property int slide: 280     // horizontal drawer slide
    readonly property int overlay: 130   // scrim backing a surface
    readonly property int morph: 320     // bar pill stretching into a panel

    // intent / hover timings (debounce, not animation lifecycle)
    readonly property int hoverIn: 80
    readonly property int hoverOut: 280
    readonly property int focusDelay: 70
    readonly property int hoverSelect: 240  // wait before hover moves selection
    readonly property int stagger: 16
    readonly property int staggerStep: 12

    // ── easing curves ─────────────────────────────────────────────────
    readonly property int enter: Easing.OutCubic   // opening: decelerate in
    readonly property int exit: Easing.InCubic     // closing: accelerate out
    readonly property int soft: Easing.OutQuint    // gentle settle
    readonly property int overshoot: Easing.OutBack
    readonly property int linear: Easing.Linear
    readonly property int spatialSpline: Easing.BezierSpline

    // Material expressive spatial: 500ms cubic-bezier
    // (0.38, 1.21, 0.22, 1) — fast launch with a soft settle.
    readonly property int spatial: 500
    readonly property var spatialCurve: [0.38, 1.21, 0.22, 1, 1, 1]

    // Caelestia-inspired expressive motion family: spatial for things that
    // move/resize (panels, drawers), effects for fades/colours/hover, and
    // emphasized for dismissals/settles (no overshoot).
    readonly property int standardSmall: 150
    readonly property int standard: 200
    readonly property int standardLarge: 260
    readonly property int standardExtraLarge: 340
    readonly property int emphasizedFast: 220
    readonly property int emphasized: 320
    readonly property int emphasizedSlow: 420
    readonly property int expressiveFastSpatial: 260
    readonly property int expressiveDefaultSpatial: 380
    readonly property int expressiveSlowSpatial: 500
    readonly property int expressiveFastEffects: 160
    readonly property int expressiveDefaultEffects: 230
    readonly property int expressiveSlowEffects: 320
    readonly property var emphasizedCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
    readonly property var expressiveCurve: [0.38, 1.21, 0.22, 1, 1, 1]

    // ── reduced motion ────────────────────────────────────────────────
    // Opt-in via MYDOTS_REDUCED_MOTION=1|true|yes|on in the session env.
    readonly property bool reduced: {
        const v = String(Quickshell.env("MYDOTS_REDUCED_MOTION") || "").toLowerCase()
        return v === "1" || v === "true" || v === "yes" || v === "on"
    }

    // duration helper for non-lifecycle animations (hover colors, node pops…)
    function dur(ms) { return root.reduced ? 0 : ms }

    // interpolate a → b by t (0..1), clamped
    function lerp(a, b, t) {
        const k = Math.max(0, Math.min(1, t))
        return a + (b - a) * k
    }

    // map progress p within [from..to] onto 0..1 (phase helper)
    function phase(p, from, to) {
        return Math.max(0, Math.min(1, (p - from) / (to - from)))
    }
}
