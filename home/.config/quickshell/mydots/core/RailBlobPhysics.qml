// RailBlobPhysics.qml — Caelestia-style velocity spring for left-rail panels.
//
// Mirrors layouts/bars/shared/BlobPhysics.qml so the side panel blob and its
// content stretch slightly along the direction of motion while sliding or
// morphing between sizes, then settle back to identity.
import QtQuick

QtObject {
    id: root

    // driven by the panel: shown during opening/open/closing
    property bool active: false
    property point center: Qt.point(0, 0)
    // Tuned below the top bar's raw scale: rail panels travel their full
    // width (~820-980px) horizontally, so the same scale produces ~2-4x the
    // absolute stretch of a top-bar dropdown and reads as far springier.
    // 0.04 matches the top bar's on-screen stretch amplitude for these widths.
    property real deformScale: 0.04 / 10000

    // symmetric 2x2 deformation matrix components
    property real m00: 1
    property real m01: 0
    property real m11: 1

    // spring velocities
    property real v00: 0
    property real v01: 0
    property real v11: 0

    property real prevX: 0
    property real prevY: 0
    property bool hasPrev: false
    property real lastMs: 0
    property bool physicsActive: false

    readonly property real det: root.m00 * root.m11 - root.m01 * root.m01
    readonly property real inv00: root.m11 / root.det
    readonly property real inv01: -root.m01 / root.det
    readonly property real inv10: -root.m01 / root.det
    readonly property real inv11: root.m00 / root.det
    readonly property real minEig: {
        const halfTr = 0.5 * (root.m00 + root.m11)
        const halfDiff = 0.5 * (root.m00 - root.m11)
        return halfTr - Math.sqrt(halfDiff * halfDiff + root.m01 * root.m01)
    }

    onActiveChanged: {
        if (root.active) {
            root.hasPrev = false
            root.lastMs = 0
            root.prevX = root.center.x
            root.prevY = root.center.y
            root.physicsActive = false
            tick.restart()
        } else {
            tick.stop()
            root.resetPhysics()
        }
    }

    function resetPhysics() {
        root.m00 = 1
        root.m01 = 0
        root.m11 = 1
        root.v00 = 0
        root.v01 = 0
        root.v11 = 0
        root.physicsActive = false
        root.hasPrev = false
        root.lastMs = 0
    }

    function step() {
        const now = Date.now()
        const cx = root.center.x
        const cy = root.center.y

        if (!root.hasPrev) {
            root.prevX = cx
            root.prevY = cy
            root.hasPrev = true
            root.lastMs = now
            return
        }

        const dt = (now - root.lastMs) / 1000
        root.lastMs = now
        if (dt > 0.1 || dt < 0.001) {
            root.prevX = cx
            root.prevY = cy
            if (root.physicsActive) root.checkAtRest(0)
            return
        }

        const velX = (cx - root.prevX) / dt
        const velY = (cy - root.prevY) / dt
        root.prevX = cx
        root.prevY = cy
        const speed = Math.sqrt(velX * velX + velY * velY)

        if (!root.physicsActive) {
            if (speed < 5) return
            root.physicsActive = true
        }

        const stretch = 1 + Math.min(speed * root.deformScale, 0.35)
        // Rail panels are much taller than top-bar popouts are wide: using
        // 1/stretch on the perpendicular axis squashes the whole height
        // visibly (the "vertical bounce" on screen). Stretch along motion
        // only and leave the cross-axis untouched, matching the top bar's
        // gentle feel instead of amplifying it on the long axis.
        const compress = 1
        let target00 = 1
        let target01 = 0
        let target11 = 1

        if (speed > 5) {
            const cosA = velX / speed
            const sinA = velY / speed
            const cos2 = cosA * cosA
            const sin2 = sinA * sinA
            const cs = cosA * sinA
            target00 = stretch * cos2 + compress * sin2
            target01 = (stretch - compress) * cs
            target11 = stretch * sin2 + compress * cos2
        }

        const stiffness = 200
        const damping = 16
        const invDamp = 1 / (1 + damping * dt)

        root.v00 = (root.v00 - stiffness * (root.m00 - target00) * dt) * invDamp
        root.m00 += root.v00 * dt
        root.v01 = (root.v01 - stiffness * (root.m01 - target01) * dt) * invDamp
        root.m01 += root.v01 * dt
        root.v11 = (root.v11 - stiffness * (root.m11 - target11) * dt) * invDamp
        root.m11 += root.v11 * dt

        root.checkAtRest(speed)
    }

    function checkAtRest(speed) {
        const eps = 0.002
        const atRest = Math.abs(root.m00 - 1) < eps && Math.abs(root.m01) < eps
            && Math.abs(root.m11 - 1) < eps && Math.abs(root.v00) < eps
            && Math.abs(root.v01) < eps && Math.abs(root.v11) < eps && speed < 5
        if (atRest) {
            root.m00 = 1
            root.m01 = 0
            root.m11 = 1
            root.v00 = 0
            root.v01 = 0
            root.v11 = 0
            root.physicsActive = false
        }
    }

    property Timer tick: Timer {
        interval: 16
        repeat: true
        running: false
        onTriggered: root.step()
    }
}
