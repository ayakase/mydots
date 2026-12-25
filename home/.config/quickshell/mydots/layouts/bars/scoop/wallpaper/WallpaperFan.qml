// WallpaperFan.qml — "Fan" wallpaper style: a hand-fan of large, slightly
// rounded cards dealt up from the bottom edge. Cards pivot around a point near
// the bottom centre and overlap tightly along an upper arc (~135°), like a
// spread deck of playing cards (without the hand). The selected card rises to
// the top, straightens and scales up. Selection is endless around the arc.
// Contract: files, openProgress, inputEnabled, selectedIndex, picked, reset(), step().
import QtQuick
import Qt5Compat.GraphicalEffects
import "../../../../core"

Item {
    id: root

    property var files: []
    property real openProgress: 0
    property bool inputEnabled: true
    property int selectedIndex: -1
    signal picked(int index)

    readonly property int cardW: 228
    readonly property int cardH: 316
    readonly property real cardRadius: 14
    // Cards pivot around a point near the bottom centre and spread over an
    // upper arc; the lower half stays empty and cards wrap around endlessly
    // through the hidden seam at the bottom.
    readonly property real ringCX: root.width / 2
    readonly property real ringCY: root.height - 16
    readonly property real ringR: Math.max(160, Math.min(540, root.height * 0.435))
    // dense hand-fan: up to 12 gaps across ~132°, capped so smaller folders
    // still keep tight overlap instead of going sparse.
    readonly property real angleStep: Math.min(12,
        root.fanSpread / Math.max(1, Math.min(12, root.files.length - 1)))
    readonly property real fanSpread: 132
    // keep only the front arc visible; the rest wait outside the faded seam.
    readonly property real hidePhase: Math.min(6.25,
        Math.max(0.75, root.files.length / 2 - 0.35))
    readonly property real entrance: Math.max(0, Math.min(1, root.openProgress))

    // continuous selection position; cards derive their circular phase from it
    property real position: 0
    property real targetPosition: 0

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function phaseFor(index) {
        const n = root.files.length
        if (n <= 0) return 0
        return root.mod(index - root.position + n / 2, n) - n / 2
    }

    function animatePosition(target) {
        root.targetPosition = target
        posAnim.stop()
        if (Math.abs(root.position - target) < 0.0005) {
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
        const n = root.files.length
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
        if (!root.inputEnabled || root.files.length === 0) return
        const next = root.mod(root.selectedIndex + delta, root.files.length)
        root.selectedIndex = next
        root.picked(next)
        root.animatePosition(root.targetPosition + delta)
    }

    function pickIndex(index) {
        if (!root.inputEnabled || root.files.length === 0) return
        const n = root.files.length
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
            readonly property real absPhase: Math.abs(card.phase)
            readonly property real lift: Math.pow(Math.max(0, 1 - Math.min(1, card.absPhase)), 2)
            readonly property real slotAngle: card.phase * root.angleStep
            readonly property real angle: card.slotAngle * root.entrance
            readonly property real angleRad: card.angle * Math.PI / 180
            readonly property real radius: root.ringR * root.entrance + 26 * card.lift * root.entrance
            readonly property real centerX: root.ringCX + card.radius * Math.sin(card.angleRad)
            readonly property real centerY: root.ringCY
                + (root.height + 160 - root.ringCY) * (1 - root.entrance)
                - card.radius * Math.cos(card.angleRad)
            readonly property real edgeFade: Math.max(0, Math.min(1,
                (root.hidePhase - card.absPhase) / 0.45))
            readonly property bool highlighted: card.lift > 0.6
            readonly property bool hovered: cardMouse.containsMouse && !card.highlighted

            visible: root.files.length > 0 && card.absPhase < root.hidePhase + 0.001
            x: card.centerX - root.cardW / 2
            y: card.centerY - root.cardH / 2
            width: root.cardW
            height: root.cardH
            rotation: card.angle
            scale: 0.90 + 0.10 * root.entrance + 0.12 * card.lift
                + (card.hovered ? 0.035 : 0)
            z: 10 - Math.min(9, card.absPhase)
            opacity: Math.min(1, root.entrance * 2.5)
                * card.edgeFade * (0.86 + 0.14 * card.lift)
            transformOrigin: Item.Center

            // card face / rounded border
            Rectangle {
                anchors.fill: parent
                radius: root.cardRadius
                color: Theme.surface
                border.width: card.highlighted ? 2 : 1
                border.color: card.highlighted
                    ? Theme.accent
                    : (card.hovered ? Theme.alpha(Theme.accent, 0.55) : Theme.alpha(Theme.line, 0.9))
            }

            // rounded-corner image clip
            Item {
                anchors.fill: parent
                anchors.margins: 1

                Rectangle {
                    id: maskRect
                    anchors.fill: parent
                    radius: Math.max(0, root.cardRadius - 1)
                    color: "black"
                    visible: false
                }

                Image {
                    id: cardImage
                    anchors.fill: parent
                    source: card.modelData && card.modelData.url ? card.modelData.url : ""
                    sourceSize.width: 480
                    sourceSize.height: 660
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    mipmap: true
                    visible: false
                }

                OpacityMask {
                    anchors.fill: parent
                    source: cardImage
                    maskSource: maskRect
                }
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
        visible: root.files.length === 0
        width: parent.width - 80
        horizontalAlignment: Text.AlignHCenter
        text: "No wallpapers"
        color: Theme.muted
        font.family: Theme.font
        font.pixelSize: 11
    }

    NumberAnimation {
        id: posAnim
        target: root
        property: "position"
        duration: Motion.slide
        easing.type: Motion.enter
    }
}
