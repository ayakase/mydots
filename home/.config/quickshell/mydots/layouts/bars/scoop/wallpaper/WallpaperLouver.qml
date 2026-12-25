// WallpaperLouver.qml — "Louver" wallpaper style: one row of tall rounded
// slats; the selected slat opens like a venetian shutter to reveal the full
// portrait card while the rest stay closed and a small ripple runs down the
// row. Circular endless selection; no sheet background (overlay style).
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
    readonly property real cardH: Math.min(432, Math.max(260, root.height * 0.36))
    readonly property real cardW: Math.round(root.cardH * 0.72)
    readonly property real gap: 14
    // wide closed slats so every other print is clearly readable; capped so
    // the whole row (including the open selected card) still fits the screen
    readonly property real maxSlatW: root.count > 1
        ? Math.max(24, (root.width - 80 - root.cardW) / (root.count - 1) - root.gap)
        : root.cardW
    readonly property real slatW: Math.round(Math.min(
        Math.max(52, root.cardW * 0.28), root.maxSlatW))
    readonly property real cardRadius: Math.max(10, Math.round(root.cardW * 0.0575))
    readonly property real baseY: Math.round(root.height * 0.52 - root.cardH / 2)

    readonly property real entrance: Math.max(0, Math.min(1, root.openProgress))
    // slats fan out from a centre stack first, then the selected one opens
    readonly property real spread: 1 - Math.pow(1 - root.entrance, 3)
    readonly property real expand: {
        const t = Math.max(0, Math.min(1, (root.entrance - 0.28) / 0.72))
        return 1 - Math.pow(1 - t, 3)
    }

    // continuous selection position for smooth circular stepping
    property real position: 0
    property real targetPosition: 0

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function phaseFor(index) {
        const n = root.count
        if (n <= 0) return 0
        return root.mod(index - root.position + n / 2, n) - n / 2
    }

    function opennessFor(index) {
        return Math.max(0, 1 - Math.min(1, Math.abs(root.phaseFor(index))))
    }

    function slotWidth(index) {
        if (root.count <= 0) return 0
        return root.slatW
            + (root.cardW - root.slatW) * root.opennessFor(index) * root.expand
    }

    function slotX(index) {
        const n = root.count
        if (n <= 0) return 0
        let total = 0
        for (let k = 0; k < n; ++k) total += root.slotWidth(k)
        total += Math.max(0, n - 1) * root.gap
        let x = (root.width - total) / 2
        for (let k = 0; k < index; ++k) x += root.slotWidth(k) + root.gap
        return x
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

    function reset(index) {
        posAnim.stop()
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
    }

    function pickIndex(index) {
        if (!root.inputEnabled || root.count === 0) return
        const n = root.count
        if (index < 0 || index >= n) return
        const delta = root.mod(index - root.targetPosition + n / 2, n) - n / 2
        root.selectedIndex = index
        root.picked(index)
        root.animatePosition(root.targetPosition + delta)
    }

    Repeater {
        model: root.files

        delegate: Item {
            id: card

            required property var modelData
            required property int index

            readonly property real phase: root.phaseFor(card.index)
            readonly property real openness: root.opennessFor(card.index)
            readonly property real absPhase: Math.abs(card.phase)
            readonly property real w: root.slotWidth(card.index)
            // every slat shares the same baseline: no lift on the open one and
            // no vertical dip while switching
            readonly property real slotY: root.baseY + (1 - root.spread) * 44
            readonly property bool selected: card.openness > 0.55
            readonly property bool hovered: cardMouse.containsMouse && !card.selected

            visible: root.count > 0
            x: {
                const cx = root.width / 2
                const bx = root.slotX(card.index) + card.w / 2
                return cx + (bx - cx) * root.spread - card.w / 2
            }
            y: card.slotY
            width: card.w
            height: root.cardH
            z: 10 - Math.min(9, card.absPhase * 2)
            opacity: Math.min(1, root.entrance * 2.6)

            // solid card face
            Rectangle {
                anchors.fill: parent
                radius: root.cardRadius
                color: Theme.surface
            }

            // window clip: the full rounded thumb slides inside; narrowing the
            // slot reveals its centre slice, widening shows the whole card
            Item {
                anchors.fill: parent
                clip: true

                Image {
                    x: (card.width - root.cardW) / 2
                    y: 0
                    width: root.cardW
                    height: root.cardH
                    source: card.modelData ? (card.modelData.thumb || card.modelData.url) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                }
            }

            // outline / selected accent stroke
            Rectangle {
                anchors.fill: parent
                radius: root.cardRadius
                color: "transparent"
                border.width: card.selected ? 2 : 1
                border.color: card.selected
                    ? Theme.accent
                    : (card.hovered ? Theme.alpha(Theme.accent, 0.55) : Theme.alpha(Theme.line, 0.9))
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
}
