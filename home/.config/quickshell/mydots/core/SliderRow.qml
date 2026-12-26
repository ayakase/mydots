// SliderRow.qml — one labelled custom slider used by the Super+U System tab.
//
// Purely presentational: the owner passes `value` and reacts to edited(v).
// While dragging, the knob follows a local copy so a slow external state poll
// cannot tug it back under the pointer. Supports click, drag and wheel; the
// optional trailing button is used for mute toggles. Shift+arrow steps by
// ~1/10 of the range (snapped to the step grid); Ctrl+arrow jumps to min/max.
import QtQuick
import QtQuick.Layouts
import "."

Item {
    id: root

    property string icon: ""
    property string label: ""
    property string valueText: ""
    property real value: 0
    property real min: 0
    property real max: 1
    property real step: 0.01
    property color accent: Theme.accent
    property string buttonIcon: ""
    property bool buttonActive: false
    property bool dragging: false
    property bool focused: false

    readonly property real displayValue: root.dragging ? root.dragValue : root.value
    readonly property real ratio: Math.max(0, Math.min(1,
        (root.displayValue - root.min) / Math.max(0.0001, root.max - root.min)))

    property real dragValue: root.value

    signal edited(real value)
    signal dragStarted()
    signal dragEnded()
    signal buttonClicked()

    implicitHeight: 48

    function quantize(v) {
        const st = root.step > 0 ? root.step : 0.01
        const n = root.min + Math.round((v - root.min) / st) * st
        return Number(Math.max(root.min, Math.min(root.max, n)).toFixed(4))
    }

    function setFromX(x) {
        const usable = Math.max(1, track.width - 14)
        const t = Math.max(0, Math.min(1, (x - 7) / usable))
        const v = root.quantize(root.min + t * (root.max - root.min))
        root.dragValue = v
        if (v !== root.value) root.edited(v)
    }

    function coarseStep() {
        const st = root.step > 0 ? root.step : 0.01
        const span = Math.max(0, root.max - root.min)
        const steps = Math.max(1, Math.round((span / 10) / st))
        return Number((steps * st).toFixed(4))
    }

    function adjust(delta, mode) {
        const dir = delta > 0 ? 1 : -1
        let v
        if (mode === "min") v = root.min
        else if (mode === "max") v = root.max
        else if (mode === "coarse")
            v = root.quantize(root.displayValue + dir * root.coarseStep())
        else
            v = root.quantize(root.displayValue + dir * root.step)
        if (v !== root.value) root.edited(v)
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -6
        anchors.rightMargin: -6
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        radius: 10
        z: -1
        color: root.focused ? Theme.alpha(Theme.accent, 0.10) : "transparent"
        border.width: 1
        border.color: root.focused ? Theme.alpha(Theme.accent, 0.55) : "transparent"
    }

    Column {
        width: parent.width
        spacing: 6

        RowLayout {
            width: parent.width
            height: 22
            spacing: 6

            Text {
                visible: root.icon !== ""
                text: root.icon
                color: root.accent
                font.family: Theme.font
                font.pixelSize: 13
            }
            Text {
                text: root.label
                color: root.focused ? Theme.accent : Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }

            Rectangle {
                visible: root.buttonIcon !== ""
                width: 26
                height: 20
                radius: 7
                color: root.buttonActive
                    ? Theme.alpha(Theme.red, 0.20)
                    : (btnHover.hovered ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.045))
                border.width: 1
                border.color: root.buttonActive ? Theme.red : Theme.line

                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                Text {
                    anchors.centerIn: parent
                    text: root.buttonIcon
                    color: root.buttonActive ? Theme.red : Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 10
                }
                HoverHandler { id: btnHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.buttonClicked()
                }
            }

            Text {
                text: root.valueText
                color: root.dragging ? root.accent : Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
                horizontalAlignment: Text.AlignRight
            }
        }

        Item {
            id: track

            width: parent.width
            height: 16

            Rectangle {
                x: 0
                y: 5
                width: parent.width
                height: 6
                radius: 3
                color: Theme.chip
            }

            Rectangle {
                x: 0
                y: 5
                width: 7 + (track.width - 14) * root.ratio
                height: 6
                radius: 3
                color: root.accent
            }

            Rectangle {
                id: knob

                x: 7 + (track.width - 14) * root.ratio - width / 2
                y: 0
                width: 16
                height: 16
                radius: 8
                color: sliderMouse.pressed || root.dragging ? root.accent : Theme.fg
                border.width: 2
                border.color: root.accent
                scale: sliderMouse.containsMouse || root.dragging ? 1.12 : 1.0

                Behavior on scale {
                    NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
                }
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            }

            MouseArea {
                id: sliderMouse

                anchors.fill: parent
                anchors.topMargin: -5
                anchors.bottomMargin: -5
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onPressed: (mouse) => {
                    root.dragValue = root.value
                    root.dragging = true
                    root.dragStarted()
                    root.setFromX(mouse.x)
                }
                onPositionChanged: (mouse) => {
                    if (pressed) root.setFromX(mouse.x)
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
                onWheel: (wheel) => {
                    wheel.accepted = true
                    root.adjust(wheel.angleDelta.y)
                }
            }
        }
    }
}
