// WallpaperFlap.qml — "Split-Flap" wallpaper style: one large portrait print
// at centre; every step is a two-phase split-flap flip (old top half folds
// down, new top revealed, then a shade sweep uncovers the new bottom half with
// a small impact settle). Previous/next prints peek from behind the sides and
// a row of tiny ticks tracks the position; no sheet background (overlay style).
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
    readonly property real cardH: Math.min(348, Math.max(230, root.height * 0.29))
    readonly property real cardW: Math.round(root.cardH * 0.723)
    readonly property real halfH: root.cardH / 2
    readonly property real cardX: Math.round(root.width / 2 - root.cardW / 2)
    readonly property real cardY: Math.round(root.height * 0.52 - root.cardH / 2)
    readonly property real peekW: Math.round(root.cardW * 0.8)
    readonly property real peekH: Math.round(root.cardH * 0.8)
    readonly property real peekOut: Math.round(root.cardW * 0.20)
    readonly property real entrance: Math.max(0, Math.min(1, root.openProgress))
    readonly property real late: {
        const t = Math.max(0, Math.min(1, (root.entrance - 0.42) / 0.58))
        return 1 - Math.pow(1 - t, 3)
    }
    // halves separate a little while the picker opens, then snap together
    readonly property real sep: 16 * (1 - root.entrance)

    // flip state: flipT 0..1 = old top half folds down; 1..2 = new bottom
    // half is uncovered from the seam downwards. Idle: flipT = 2.
    property int fromIndex: 0
    property int toIndex: 0
    property real flipT: 2
    property real settleY: 0
    property bool fastFlip: false

    readonly property bool flipping: root.flipT < 2
    readonly property real phaseA: Math.max(0, Math.min(1, root.flipT))
    readonly property real phaseB: Math.max(0, Math.min(1, root.flipT - 1))

    function mod(n, m) {
        return ((n % m) + m) % m
    }

    function itemAt(index) {
        if (root.count <= 0) return ""
        const k = root.mod(index, root.count)
        const it = root.files[k]
        return it ? (it.thumb || it.url) : ""
    }

    function startFlip(from, to, fast) {
        flipAnim.stop()
        settleAnim.stop()
        root.settleY = 0
        if (root.count <= 1 || from === to) {
            root.fromIndex = to
            root.toIndex = to
            root.flipT = 2
            return
        }
        root.fromIndex = from
        root.toIndex = to
        root.flipT = 0
        root.fastFlip = fast
        flipAnim.duration = Motion.reduced ? 0 : (fast ? 190 : 320)
        flipAnim.start()
    }

    function reset(index) {
        flipAnim.stop()
        settleAnim.stop()
        root.settleY = 0
        root.flipT = 2
        const n = root.count
        if (n <= 0) {
            root.selectedIndex = -1
            root.fromIndex = 0
            root.toIndex = 0
            return
        }
        const idx = Math.max(0, Math.min(n - 1, index))
        root.selectedIndex = idx
        root.fromIndex = idx
        root.toIndex = idx
    }

    function step(delta) {
        if (!root.inputEnabled || root.count === 0) return
        const wasFlipping = root.flipping
        const from = wasFlipping ? root.toIndex : root.selectedIndex
        const next = root.mod(root.selectedIndex + delta, root.count)
        root.selectedIndex = next
        root.picked(next)
        root.startFlip(from, next, wasFlipping)
    }

    // ── peeks behind the hero ───────────────────────────────────────────
    Item {
        id: prevPeek

        readonly property int idx: root.count > 0
            ? root.mod(root.selectedIndex - 1, root.count) : 0

        visible: root.count > 1
        x: root.cardX - root.peekOut * root.late
        y: root.cardY + (root.cardH - root.peekH) / 2 + 14
            + (1 - root.entrance) * 46 + root.settleY
        width: root.peekW
        height: root.peekH
        rotation: -9 * root.late
        transformOrigin: Item.Center
        opacity: root.late * 0.96
        z: 3

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Theme.surface
            border.width: 1
            border.color: Theme.line
        }
        Image {
            anchors.fill: parent
            source: root.itemAt(prevPeek.idx)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.step(-1)
            onWheel: (wheel) => {
                wheel.accepted = true
                root.step(wheel.angleDelta.y > 0 ? -1 : 1)
            }
        }
    }

    Item {
        id: nextPeek

        readonly property int idx: root.count > 0
            ? root.mod(root.selectedIndex + 1, root.count) : 0

        visible: root.count > 1
        x: root.cardX + root.cardW - root.peekW + root.peekOut * root.late
        y: root.cardY + (root.cardH - root.peekH) / 2 + 14
            + (1 - root.entrance) * 46 + root.settleY
        width: root.peekW
        height: root.peekH
        rotation: 9 * root.late
        transformOrigin: Item.Center
        opacity: root.late * 0.96
        z: 3

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Theme.surface
            border.width: 1
            border.color: Theme.line
        }
        Image {
            anchors.fill: parent
            source: root.itemAt(nextPeek.idx)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.step(1)
            onWheel: (wheel) => {
                wheel.accepted = true
                root.step(wheel.angleDelta.y > 0 ? -1 : 1)
            }
        }
    }

    // ── hero split-flap print ───────────────────────────────────────────
    Item {
        id: hero

        x: root.cardX
        y: root.cardY + (1 - root.entrance) * 46 + root.settleY
        width: root.cardW
        height: root.cardH
        z: 5

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Theme.surface
            opacity: 1 - root.sep / 16
        }

        // top half: static new top, with the old top flap folding down over it
        Item {
            id: topWrap

            x: 0
            y: -root.sep
            width: root.cardW
            height: root.halfH
            clip: true

            Image {
                x: 0
                y: 0
                width: root.cardW
                height: root.cardH
                source: root.itemAt(root.toIndex)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
            }

            Item {
                id: topFlap

                visible: root.flipT < 1
                x: 0
                y: 0
                width: root.cardW
                height: root.halfH
                transformOrigin: Item.Bottom

                transform: Rotation {
                    origin.x: 0
                    origin.y: root.halfH
                    axis.x: 1
                    axis.y: 0
                    axis.z: 0
                    angle: -90 * root.phaseA
                }

                Image {
                    x: 0
                    y: 0
                    width: root.cardW
                    height: root.cardH
                    source: root.itemAt(root.fromIndex)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                }
                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                    opacity: 0.32 * root.phaseA
                }
            }
        }

        // bottom half: old bottom, with the new bottom uncovered from the seam
        Item {
            id: bottomWrap

            x: 0
            y: root.halfH + root.sep
            width: root.cardW
            height: root.halfH
            clip: true

            Image {
                x: 0
                y: -root.halfH
                width: root.cardW
                height: root.cardH
                source: root.itemAt(root.fromIndex)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
            }

            Item {
                id: bottomReveal

                x: 0
                y: 0
                width: root.cardW
                height: root.halfH * root.phaseB
                clip: true
                visible: root.phaseB > 0.0001

                Image {
                    x: 0
                    y: -root.halfH
                    width: root.cardW
                    height: root.cardH
                    source: root.itemAt(root.toIndex)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                }
                // leading-edge shade of the falling flap
                Rectangle {
                    x: 0
                    y: parent.height - 4
                    width: parent.width
                    height: 4
                    color: "#000000"
                    opacity: 0.35 * (1 - root.phaseB)
                }
            }
        }

        // thin seam line on the equator
        Rectangle {
            x: 0
            y: root.halfH - 1
            width: root.cardW
            height: 2
            radius: 1
            color: root.flipping ? Theme.accent : Theme.alpha(Theme.fg, 0.22)
            opacity: root.flipping ? 0.92
                : Math.max(0, 1 - root.sep / 16) * 0.42
        }

        // outline / accent stroke
        Rectangle {
            anchors.fill: parent
            radius: 14
            color: "transparent"
            border.width: root.flipping ? 2 : 1
            border.color: root.flipping ? Theme.accent : Theme.alpha(Theme.line, 0.9)
            opacity: 1 - root.sep / 16
        }

        MouseArea {
            id: heroMouse
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true

            onClicked: {}
            onWheel: (wheel) => {
                wheel.accepted = true
                root.step(wheel.angleDelta.y > 0 ? -1 : 1)
            }
        }
    }

    // ── tick row ────────────────────────────────────────────────────────
    Row {
        id: ticks

        x: Math.round((root.width - ticks.implicitWidth) / 2)
        y: root.cardY + root.cardH + 30 + (1 - root.entrance) * 34 + root.settleY
        height: 5
        spacing: 6
        opacity: root.late
        visible: root.count > 0

        Repeater {
            model: root.count

            delegate: Rectangle {
                required property int index

                anchors.verticalCenter: parent.verticalCenter
                width: index === root.selectedIndex ? 20 : 6
                height: 5
                radius: 3
                color: index === root.selectedIndex
                    ? Theme.accent : Theme.alpha(Theme.fg, 0.24)

                Behavior on width {
                    NumberAnimation {
                        duration: Motion.dur(Motion.card)
                        easing.type: Motion.enter
                    }
                }
                Behavior on color {
                    ColorAnimation { duration: Motion.dur(Motion.fast) }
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
        id: flipAnim
        target: root
        property: "flipT"
        from: 0
        to: 2
        easing.type: Easing.InOutQuad
        onFinished: {
            root.fromIndex = root.toIndex
            settleAnim.restart()
        }
    }

    SequentialAnimation {
        id: settleAnim

        NumberAnimation {
            target: root
            property: "settleY"
            from: 5
            to: 0
            duration: Motion.reduced ? 0 : 160
            easing.type: Easing.OutCubic
        }
    }
}
