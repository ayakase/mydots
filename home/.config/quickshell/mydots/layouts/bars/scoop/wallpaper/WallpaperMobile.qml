// WallpaperMobile.qml — "Mobile" wallpaper style: landscape prints hang from
// thin cords on a horizontal rail like a hanging mobile; the selected print
// hangs lowest at centre, the rest rise, shrink and overlap outwards, tipping
// slightly like a balance on selection changes. Cords drop out of the rail on
// open with a small stagger. Circular endless selection; no sheet background
// (overlay style).
// Contract: files, openProgress, inputEnabled, selectedIndex, picked, reset(), step().
import QtQuick
import "../../../../core"

Item {
    id: root

    property var files: []
    property real openProgress: 0
    property bool inputEnabled: true
    property int selectedIndex: -1
    signal picked(int index)

    readonly property int count: root.files ? root.files.length : 0
    // landscape prints (14:9); responsive so short screens still fit the rail
    readonly property real baseH: Math.min(270, Math.max(180, Math.round(root.height * 0.225)))
    readonly property real baseW: Math.round(root.baseH * 14 / 9)
    readonly property real railY: 108
    readonly property real railW: Math.min(root.width - 280, 1560)
    readonly property real centerX: root.width / 2
    readonly property real selectedTop: Math.round(root.height * 0.56)
    readonly property real topLimit: root.railY + 18
    readonly property real entrance: Math.max(0, Math.min(1, root.openProgress))

    // continuous selection position for smooth circular stepping
    property real position: 0
    property real targetPosition: 0
    // damped pendulum wobble triggered on selection changes
    property real swing: 0
    property int swingDir: 1
    // fixed per-session seed for the slightly irregular card gaps
    readonly property int seed: Math.floor(Math.random() * 100000)

    readonly property var sideOffsets: {
        const pos = [0]
        const neg = [0]
        for (let k = 1; k <= 8; ++k) {
            const base = 322 - 44 * k
            pos.push(pos[k - 1] + base * root.gapFactor(k, 1))
            neg.push(neg[k - 1] + base * root.gapFactor(k, -1))
        }
        return { pos: pos, neg: neg }
    }

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function phaseFor(index) {
        const n = root.count
        if (n <= 0) return 0
        return root.mod(index - root.position + n / 2, n) - n / 2
    }

    function visibleHalf() {
        return Math.min(3.0, Math.max(1.6, root.count / 2 - 0.35))
    }

    function cardScale(ap) {
        return 1 / (1 + 0.32 * Math.pow(ap, 1.05))
    }

    function gapFactor(k, dir) {
        const salt = k * 2 + (dir < 0 ? 0 : 1)
        const x = Math.sin((root.seed + salt * 97) * 12.9898) * 43758.5453
        return 0.9 + 0.2 * (x - Math.floor(x))
    }

    // x offset from centre: closer than before (base gap 322 - 44k), with
    // each gap between consecutive cards jittered by 0.9..1.1
    function attachX(phase) {
        const ap = Math.abs(phase)
        const side = phase < 0 ? root.sideOffsets.neg : root.sideOffsets.pos
        const last = side.length - 1
        const k = Math.min(last, Math.floor(ap))
        const frac = Math.max(0, Math.min(1, ap - k))
        let dist = side[k]
        if (k < last) dist += frac * (side[k + 1] - side[k])
        return root.centerX + (phase < 0 ? -dist : dist)
    }

    // 0..1 rise toward the rail, shared by available vertical space
    function riseFrac(ap) {
        const t = Math.max(0, Math.min(1, ap / 3.0))
        return Math.pow(t, 1.65)
    }

    function finalTop(ap) {
        return root.selectedTop
            - (root.selectedTop - root.topLimit) * root.riseFrac(ap)
    }

    function cardOpacityFor(ap) {
        const h = root.visibleHalf()
        return Math.max(0, Math.min(1, (h - ap) / 0.8))
    }

    // 0..1 drop progress; outer prints drop first, selected drops last
    function dropFor(ap) {
        const stagger = 1 - Math.min(1, ap / 3)
        const t = Math.max(0, Math.min(1, (root.entrance - 0.18 * stagger) / 0.82))
        return t <= 0 ? 0 : (t >= 1 ? 1 : 1 - Math.pow(1 - t, 3))
    }

    function animatePosition(target) {
        root.targetPosition = target
        posAnim.stop()
        if (Math.abs(root.position - target) < 0.0005 || Motion.reduced) {
            root.position = target
            root.targetPosition = target
            return
        }
        posAnim.from = root.position
        posAnim.to = target
        posAnim.start()
    }

    function kickSwing(delta) {
        if (Motion.reduced || Math.abs(delta) < 0.0001) return
        root.swingDir = delta > 0 ? 1 : -1
        root.swing = 1
        swingAnim.restart()
    }

    function reset(index) {
        posAnim.stop()
        swingAnim.stop()
        root.swing = 0
        const n = root.count
        if (n <= 0) {
            root.selectedIndex = -1
            root.position = 0
            root.targetPosition = 0
            return
        }
        const idx = Math.max(0, Math.min(n - 1, index))
        root.selectedIndex = idx
        root.position = idx
        root.targetPosition = idx
    }

    function step(delta) {
        if (!root.inputEnabled || root.count === 0) return
        const next = root.mod(root.selectedIndex + delta, root.count)
        root.selectedIndex = next
        root.picked(next)
        root.animatePosition(root.targetPosition + delta)
        root.kickSwing(delta)
    }

    function pickIndex(index) {
        if (!root.inputEnabled || root.count === 0) return
        const n = root.count
        if (index < 0 || index >= n) return
        const delta = root.mod(index - root.targetPosition + n / 2, n) - n / 2
        root.selectedIndex = index
        root.picked(index)
        root.animatePosition(root.targetPosition + delta)
        root.kickSwing(delta)
    }

    // ── rail ────────────────────────────────────────────────────────────
    Rectangle {
        id: rail

        readonly property real grow: 1 - Math.pow(1 - root.entrance, 3)

        x: Math.round((root.width - width) / 2)
        y: root.railY
        width: root.railW * rail.grow
        height: 1
        radius: 0.5
        color: Theme.alpha(Theme.fg, 0.20)
        visible: root.entrance > 0.01
    }

    // ── cords ───────────────────────────────────────────────────────────
    Repeater {
        model: root.files

        delegate: Rectangle {
            id: cord

            required property var modelData
            required property int index

            readonly property real phase: root.phaseFor(cord.index)
            readonly property real ap: Math.abs(cord.phase)
            readonly property real ax: root.attachX(cord.phase)
            readonly property real drop: root.dropFor(cord.ap)
            readonly property real ay: root.railY
                + (root.finalTop(cord.ap) - root.railY) * cord.drop
            readonly property real fade: root.cardOpacityFor(cord.ap)

            visible: root.count > 0 && cord.fade > 0.001
                && cord.ay > root.railY + 0.5
            x: cord.ax - 1.5
            y: root.railY
            width: 3
            height: Math.max(0, cord.ay - root.railY)
            radius: 1.5
            color: cord.ap < 0.5
                ? Theme.alpha(Theme.accent, 0.9)
                : Theme.alpha(Theme.fg, 0.30)
            opacity: cord.fade * Math.min(1, root.entrance * 3)
            z: 1
        }
    }

    // ── hanging prints ──────────────────────────────────────────────────
    Repeater {
        model: root.files

        delegate: Item {
            id: card

            required property var modelData
            required property int index

            readonly property real phase: root.phaseFor(card.index)
            readonly property real ap: Math.abs(card.phase)
            readonly property int dir: card.phase < 0 ? -1 : 1
            readonly property real scaleF: root.cardScale(card.ap)
            readonly property real w: root.baseW * card.scaleF
            readonly property real h: root.baseH * card.scaleF
            readonly property real ax: root.attachX(card.phase)
            readonly property real drop: root.dropFor(card.ap)
            readonly property real ay: root.railY
                + (root.finalTop(card.ap) - root.railY) * card.drop
            readonly property real fade: root.cardOpacityFor(card.ap)
            readonly property real cardRadius: Math.max(6, Math.round(card.w * 0.043))
            readonly property bool selected: card.ap < 0.5
            readonly property bool hovered: cardMouse.containsMouse && !card.selected

            visible: root.count > 0 && card.fade > 0.001
            x: card.ax - card.w / 2
            y: card.ay
            width: card.w
            height: card.h
            rotation: card.dir * Math.min(card.ap, 3.2) * 2.4
                + root.swing * root.swingDir * 7.0 * (1 - 0.05 * card.ap)
            transformOrigin: Item.Top
            z: 12 - card.ap * 1.5
            opacity: card.fade * Math.min(1, root.entrance * 3)

            Rectangle {
                anchors.fill: parent
                radius: card.cardRadius
                color: Theme.surface
            }

            Image {
                anchors.fill: parent
                source: card.modelData
                    ? (card.modelData.land || card.modelData.strip || card.modelData.url)
                    : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
            }

            Rectangle {
                anchors.fill: parent
                radius: card.cardRadius
                color: "transparent"
                border.width: card.selected ? 2 : 1
                border.color: card.selected
                    ? Theme.accent
                    : (card.hovered
                        ? Theme.alpha(Theme.accent, 0.55)
                        : Theme.alpha(Theme.line, 0.9))
            }

            MouseArea {
                id: cardMouse
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: root.pickIndex(card.index)
                onWheel: (wheel) => {
                    wheel.accepted = true
                    root.step(wheel.angleDelta.y > 0 ? -1 : 1)
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.count === 0
        text: "No wallpapers"
        color: Theme.muted
        font.family: Theme.font
        font.pixelSize: 11
    }

    NumberAnimation {
        id: posAnim
        target: root
        property: "position"
        duration: Motion.reduced ? 0 : Motion.spatial
        easing.type: Motion.spatialSpline
        easing.bezierCurve: Motion.spatialCurve
    }

    NumberAnimation {
        id: swingAnim
        target: root
        property: "swing"
        from: 1
        to: 0
        duration: Motion.reduced ? 0 : 900
        easing.type: Easing.OutElastic
        easing.amplitude: 1.0
        easing.period: 0.35
    }
}
