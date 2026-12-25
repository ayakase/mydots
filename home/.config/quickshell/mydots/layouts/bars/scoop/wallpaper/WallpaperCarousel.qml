// WallpaperCarousel.qml — "Strip" wallpaper style: one endless horizontal row
// of touching slanted parallelogram cards. Contract shared by all wallpaper
// styles (see wallpaper/README.md):
//   properties: files, openProgress, inputEnabled
//   state: selectedIndex (style-owned)
//   signals: picked(index)
//   methods: reset(index), step(delta)
import QtQuick
import QtQuick.Shapes
import "../../../../core"

Item {
    id: root

    property var files: []
    property real openProgress: 0
    property bool inputEnabled: true
    property int selectedIndex: -1
    signal picked(int index)

    readonly property int cardW: 220
    readonly property int cardH: 140
    readonly property int slant: 36
    readonly property int slotRadius: 12
    readonly property var cardSlots: {
        const out = []
        for (let k = -root.slotRadius; k <= root.slotRadius; ++k)
            out.push({ offset: k })
        return out
    }

    // endless carousel: slots form a fixed window around baseSelected; the
    // animated scrollPos moves them, and on settle the base shifts.
    property int baseSelected: 0
    property int targetScroll: 0
    property real scrollPos: 0

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function reset(index) {
        scrollAnim.stop()
        const n = root.files.length
        if (n <= 0) {
            root.selectedIndex = -1
            root.baseSelected = 0
            root.targetScroll = 0
            root.scrollPos = 0
            return
        }
        const idx = Math.max(0, Math.min(n - 1, index))
        root.selectedIndex = idx
        root.baseSelected = idx
        root.targetScroll = 0
        root.scrollPos = 0
    }

    function animateScroll(target) {
        root.targetScroll = target
        scrollAnim.stop()
        if (Math.abs(root.scrollPos - target) < 0.0005) {
            root.scrollPos = target
            root.settleScroll()
            return
        }
        scrollAnim.from = root.scrollPos
        scrollAnim.to = target
        scrollAnim.start()
    }

    function settleScroll() {
        const n = root.files.length
        if (n <= 0) {
            root.targetScroll = 0
            root.scrollPos = 0
            return
        }
        const shift = root.targetScroll
        if (shift !== 0) {
            root.baseSelected = root.mod(root.baseSelected + shift, n)
            root.selectedIndex = root.baseSelected
        }
        root.scrollPos = 0
        root.targetScroll = 0
    }

    // click a visible card: slide its slot into the centre (selection only)
    function pickOffset(offset) {
        if (!root.inputEnabled) return
        const n = root.files.length
        if (n <= 0) return
        root.selectedIndex = root.mod(root.baseSelected + offset, n)
        root.picked(root.selectedIndex)
        root.animateScroll(offset)
    }

    function step(delta) {
        if (!root.inputEnabled || root.files.length === 0) return
        const nextTarget = root.targetScroll + delta
        if (Math.abs(nextTarget) > root.slotRadius - 1) return
        root.selectedIndex = root.mod(root.baseSelected + nextTarget, root.files.length)
        root.picked(root.selectedIndex)
        root.animateScroll(nextTarget)
    }

    Repeater {
        model: root.cardSlots

        delegate: Item {
            id: card

            required property var modelData
            readonly property int offset: card.modelData.offset
            readonly property int realIndex: root.files.length > 0
                ? root.mod(root.baseSelected + card.offset, root.files.length)
                : -1
            readonly property var item: card.realIndex >= 0
                ? root.files[card.realIndex] : null
            readonly property bool selected: card.offset === root.targetScroll

            visible: root.files.length > 0
            x: root.width / 2 - (root.cardW + root.slant) / 2
                + (card.offset - root.scrollPos) * root.cardW
            y: (root.height - root.cardH) / 2
            width: root.cardW + root.slant
            height: root.cardH
            z: card.selected ? 3 : 1
            scale: card.selected ? 1.13 : 1.0
            opacity: card.selected ? 1.0 : 0.68
            transformOrigin: Item.Center

            Behavior on scale {
                NumberAnimation {
                    duration: Motion.card
                    easing.type: Motion.enter
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: Motion.dur(Motion.fast) }
            }

            // placeholder / fallback fill
            Shape {
                anchors.fill: parent
                antialiasing: true

                ShapePath {
                    fillColor: Theme.surface
                    strokeWidth: 0

                    startX: root.slant
                    startY: 0
                    PathLine { x: root.cardW + root.slant; y: 0 }
                    PathLine { x: root.cardW; y: root.cardH }
                    PathLine { x: 0; y: root.cardH }
                    PathLine { x: root.slant; y: 0 }
                }
            }

            Image {
                id: wallpaperImage

                x: 0
                y: 0
                width: root.cardW
                height: root.cardH
                source: card.item ? card.item.url : ""
                sourceSize.width: 440
                sourceSize.height: 280
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
                visible: status === Image.Ready
                // shear the image into the same parallelogram as the outline
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(
                        1, -root.slant / root.cardH, 0, root.slant,
                        0, 1, 0, 0,
                        0, 0, 1, 0,
                        0, 0, 0, 1)
                }
            }

            // outline / selected accent stroke
            Shape {
                anchors.fill: parent
                antialiasing: true

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: card.selected ? Theme.accent : Theme.alpha(Theme.line, 0.9)
                    strokeWidth: card.selected ? 2 : 1

                    startX: root.slant
                    startY: 0
                    PathLine { x: root.cardW + root.slant; y: 0 }
                    PathLine { x: root.cardW; y: root.cardH }
                    PathLine { x: 0; y: root.cardH }
                    PathLine { x: root.slant; y: 0 }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: root.pickOffset(card.offset)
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
        id: scrollAnim
        target: root
        property: "scrollPos"
        duration: Motion.slide
        easing.type: Motion.enter
        onFinished: root.settleScroll()
    }
}
