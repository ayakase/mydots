// VerticalSlider.qml — tall vertical fader used by the sidebar controls panel.
// Same interaction contract as SliderRow: owner passes value/min/max/step,
// listens to edited(v), dragStarted(), dragEnded(). Supports click, drag,
// wheel; while dragging a local copy follows the pointer so background polls
// cannot tug the knob back.
import QtQuick
import "."

Item {
    id: root

    property real value: 0
    property real min: 0
    property real max: 100
    property real step: 1
    property color accent: Theme.accent
    property bool muted: false
    property bool dragging: false
    property real dragValue: value

    readonly property real displayValue: root.dragging ? root.dragValue : root.value
    readonly property real ratio: Math.max(0, Math.min(1,
        (root.displayValue - root.min) / Math.max(0.0001, root.max - root.min)))

    signal edited(real value)
    signal dragStarted()
    signal dragEnded()

    implicitWidth: 64
    implicitHeight: 220

    function quantize(v) {
        const st = root.step > 0 ? root.step : 0.01
        const n = root.min + Math.round((v - root.min) / st) * st
        return Number(Math.max(root.min, Math.min(root.max, n)).toFixed(4))
    }

    function setFromY(y) {
        const knobH = 26
        const usable = Math.max(1, height - knobH)
        const t = 1 - Math.max(0, Math.min(1, (y - knobH / 2) / usable))
        const v = root.quantize(root.min + t * (root.max - root.min))
        root.dragValue = v
        if (v !== root.value) root.edited(v)
    }

    function adjust(delta) {
        const dir = delta > 0 ? 1 : -1
        const v = root.quantize(root.displayValue + dir * root.step)
        if (v !== root.value) root.edited(v)
    }

    Item {
        id: zone

        anchors.fill: parent

        // recessed rail
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            width: 12
            height: parent.height
            radius: 6
            color: Theme.alpha(Theme.fg, 0.055)
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.05)
        }

        // filled part rises from the bottom to the knob centre
        Rectangle {
            id: fill

            anchors.horizontalCenter: parent.horizontalCenter
            y: knob.y + knob.height / 2
            width: 12
            height: Math.max(0, zone.height - y)
            radius: 6
            opacity: root.muted ? 0.38 : 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.accent }
                GradientStop { position: 1.0; color: Theme.alpha(root.accent, 0.50) }
            }
            Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
        }

        Rectangle {
            id: knob

            anchors.horizontalCenter: parent.horizontalCenter
            y: (zone.height - height) * (1 - root.ratio)
            width: 26
            height: 26
            radius: 13
            color: Theme.bg
            border.width: 3
            border.color: root.accent
            scale: root.dragging || mouse.containsMouse ? 1.12 : 1.0

            Behavior on scale {
                NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: 4
                color: root.accent
                opacity: root.muted ? 0.45 : 1
            }
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onPressed: (m) => {
                root.dragValue = root.value
                root.dragging = true
                root.dragStarted()
                root.setFromY(m.y)
            }
            onPositionChanged: (m) => {
                if (pressed) root.setFromY(m.y)
            }
            onReleased: {
                if (root.dragging) {
                    root.dragging = false
                    root.dragEnded()
                }
            }
            onCanceled: {
                if (root.dragging) {
                    root.dragging = false
                    root.dragEnded()
                }
            }
            onWheel: (w) => {
                w.accepted = true
                root.adjust(w.angleDelta.y)
            }
        }
    }
}
