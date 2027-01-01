// LeftRail.qml — the sidebar: Caelestia-style persistent left bar seamlessly
// merged with a thin right/bottom border and rounded inner corners. It stays
// visible as the anchor for every sidebar panel and embeds live hardware
// sliders directly on the bar.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "."

PanelWindow {
    id: root

    property string active: ""
    signal triggered(string id, real centerY)
    signal hovered(string id, real centerY)

    // ── hardware sliders embedded on the sidebar ────────────────────────
    property int brightness: 100
    property int kbdLevel: 0
    property int kbdMax: 0
    property int volume: 0
    property bool volMuted: false
    property bool brightnessDragging: false
    property bool kbdDragging: false
    property bool volumeDragging: false
    property double syncHold: 0

    function syncFromStats() {
        root.kbdMax = SystemStats.kbdBacklightMax
        if (Date.now() < root.syncHold) return
        if (!root.brightnessDragging && SystemStats.backlight > 0)
            root.brightness = Math.min(100, Math.max(1, SystemStats.backlight))
        if (!root.kbdDragging) {
            const raw = SystemStats.kbdBacklight
            root.kbdLevel = raw < 0 ? 0 : Math.min(root.kbdMax, Math.max(0, raw))
        }
        if (!root.volumeDragging)
            root.volume = Math.min(100, Math.max(0, Math.round(SystemStats.vol * 100)))
        root.volMuted = SystemStats.volMuted
    }

    function kbdLabel(level, mx) {
        if (level <= 0) return "Off"
        if (mx === 3) return ["Off", "Low", "Med", "High"][level] || (level + " / " + mx)
        return level + " / " + mx
    }

    Component.onCompleted: root.syncFromStats()

    Connections {
        target: SystemStats
        function onStatsChanged() { root.syncFromStats() }
        function onVolChanged() {
            if (Date.now() >= root.syncHold && !root.volumeDragging)
                root.volume = Math.min(100, Math.max(0, Math.round(SystemStats.vol * 100)))
        }
        function onVolMutedChanged() { root.volMuted = SystemStats.volMuted }
    }

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }
    readonly property bool frameOn: ShellLayout.barSurface

    screen: root.targetScreen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-sidebar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Only the rail strip accepts pointer input; frame borders pass clicks.
    mask: Region {
        x: 0
        y: ShellLayout.barInset
        width: ShellLayout.railWidth
        height: root.height - ShellLayout.barInset
    }

    // ── frame geometry ──────────────────────────────────────────────────
    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: ShellLayout.railWidth
        color: Theme.bg
    }

    Rectangle {
        visible: root.frameOn
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: ShellLayout.railBorder
        color: Theme.bg
    }

    Rectangle {
        visible: root.frameOn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: ShellLayout.railBorder
        color: Theme.bg
    }

    // Rounded inner corners where the bar meets the bar/top and borders.
    Item {
        visible: root.frameOn
        anchors.fill: parent

        Corner {
            x: ShellLayout.railWidth
            y: ShellLayout.barInset
        }
        Corner {
            x: root.width - ShellLayout.railBorder - ShellLayout.railCorner
            y: ShellLayout.barInset
            rotation: 90
        }
        Corner {
            x: root.width - ShellLayout.railBorder - ShellLayout.railCorner
            y: root.height - ShellLayout.railBorder - ShellLayout.railCorner
            rotation: 180
        }
        Corner {
            x: ShellLayout.railWidth
            y: root.height - ShellLayout.railBorder - ShellLayout.railCorner
            rotation: 270
        }
    }

    component Corner: Shape {
        implicitWidth: ShellLayout.railCorner
        implicitHeight: ShellLayout.railCorner
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Theme.bg

            PathLine {
                x: ShellLayout.railCorner
                y: 0
            }
            PathArc {
                x: 0
                y: ShellLayout.railCorner
                radiusX: ShellLayout.railCorner
                radiusY: ShellLayout.railCorner
                direction: PathArc.Counterclockwise
            }
        }
    }

    // ── top-left logo ───────────────────────────────────────────────────
    Image {
        source: "../assets/cachyos-logo.png"
        x: Math.round((ShellLayout.railWidth - 22) / 2)
        y: 9
        width: 22
        height: 22
        fillMode: Image.PreserveAspectFit
        sourceSize.width: 64
        sourceSize.height: 64
        asynchronous: false
    }

    function centerFor(id) {
        const item = buttonColumn.children.find(c => c && c.id === id)
        return item && typeof item.centerY === "function" ? item.centerY() : 0
    }

    // ── rail buttons ────────────────────────────────────────────────────
    ColumnLayout {
        id: buttonColumn
        anchors.left: parent.left
        width: ShellLayout.railWidth
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: ShellLayout.barInset + 126
        anchors.bottomMargin: ShellLayout.railBorder + 12
        spacing: 6

        RailButton { icon: "󰒓"; id: "settings" }
        RailButton { icon: "󰂚"; id: "notifications" }
        RailButton { icon: "󰇮"; id: "mail" }
        RailButton { icon: "󰅍"; id: "clipboard" }
        RailButton { icon: "󰌌"; id: "keys" }
        RailButton { icon: "󰆿"; id: "cursor" }

        Item { Layout.fillHeight: true }

        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            RailFader {
                width: 46
                height: 216
                icon: "󰃠"
                segments: 4
                accent: Theme.yellow
                value: root.brightness
                min: 1
                max: 100
                step: 1
                valueText: Math.round(root.brightness) + "%"
                onEdited: (v) => {
                    const n = Math.round(v)
                    root.brightness = n
                    root.syncHold = Date.now() + 900
                    SystemSettings.setBacklight(n)
                }
                onDragStarted: root.brightnessDragging = true
                onDragEnded: root.brightnessDragging = false
            }

            RailFader {
                visible: root.kbdMax > 0
                width: 46
                height: 216
                icon: "󰌌"
                segments: Math.max(2, root.kbdMax)
                accent: Theme.teal
                value: root.kbdLevel
                min: 0
                max: Math.max(1, root.kbdMax)
                step: 1
                valueText: root.kbdLabel(Math.round(root.kbdLevel), root.kbdMax)
                onEdited: (v) => {
                    const n = Math.round(v)
                    root.kbdLevel = n
                    root.syncHold = Date.now() + 900
                    SystemSettings.setKbdBacklight(n)
                }
                onDragStarted: root.kbdDragging = true
                onDragEnded: root.kbdDragging = false
            }

            RailFader {
                width: 46
                height: 216
                icon: root.volMuted ? "󰝟" : "󰕾"
                accent: root.volMuted ? Theme.red : Theme.accent
                muted: root.volMuted
                clickableIcon: true
                segments: 4
                value: root.volume
                min: 0
                max: 100
                step: 1
                valueText: root.volMuted ? "Muted" : (Math.round(root.volume) + "%")
                onEdited: (v) => {
                    const n = Math.round(v)
                    root.volume = n
                    root.syncHold = Date.now() + 900
                    SystemSettings.setVolume(n)
                }
                onDragStarted: root.volumeDragging = true
                onDragEnded: root.volumeDragging = false
                onIconClicked: {
                    root.volMuted = !root.volMuted
                    root.syncHold = Date.now() + 900
                    SystemSettings.toggleMute()
                }
            }
        }

        Item { Layout.fillHeight: true }

        RailButton { icon: "󰐥"; id: "power" }
    }

    component RailButton: Rectangle {
        id: btn

        required property string icon
        required property string id

        readonly property bool on: root.active === btn.id

        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 34
        implicitHeight: 34
        radius: 11
        color: btn.on ? Theme.alpha(Theme.accent, 0.22)
            : (hover.hovered ? Theme.alpha(Theme.fg, 0.08) : "transparent")
        border.width: btn.on ? 1 : 0
        border.color: Theme.alpha(Theme.accent, 0.45)
        scale: hover.hovered ? 1.08 : 1

        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        Behavior on scale {
            NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
        }

        Text {
            anchors.centerIn: parent
            text: btn.icon
            color: btn.on ? Theme.accent
                : (hover.hovered ? Theme.fg : Theme.muted)
            font.family: Theme.font
            font.pixelSize: 16
        }

        function centerY() {
            return btn.mapToItem(null, btn.width / 2, btn.height / 2).y
        }

        HoverHandler {
            id: hover
            onHoveredChanged: if (hovered) root.hovered(btn.id, btn.centerY())
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.triggered(btn.id, btn.centerY())
        }
    }

    // ── compact vertical fader card embedded in the sidebar ────────────
    component RailFader: Item {
        id: fader

        required property string icon
        required property string valueText
        required property real value
        property real min: 0
        property real max: 100
        property real step: 1
        property int segments: 4
        property color accent: Theme.accent
        property bool muted: false
        property bool clickableIcon: false
        property bool dragging: false
        property real dragValue: value

        readonly property real displayValue: fader.dragging ? fader.dragValue : fader.value
        readonly property real ratio: Math.max(0, Math.min(1,
            (fader.displayValue - fader.min) / Math.max(0.0001, fader.max - fader.min)))
        readonly property bool active: gaugeMouse.containsMouse
            || iconMouse.containsMouse || fader.dragging

        signal edited(real value)
        signal dragStarted()
        signal dragEnded()
        signal iconClicked()

        function quantize(v) {
            const st = fader.step > 0 ? fader.step : 0.01
            const n = fader.min + Math.round((v - fader.min) / st) * st
            return Number(Math.max(fader.min, Math.min(fader.max, n)).toFixed(4))
        }

        function setFromY(y) {
            const usable = Math.max(1, gauge.height - knob.height)
            const t = 1 - Math.max(0, Math.min(1, (y - knob.height / 2) / usable))
            const v = fader.quantize(fader.min + t * (fader.max - fader.min))
            fader.dragValue = v
            if (v !== fader.value) fader.edited(v)
        }

        function adjust(delta) {
            const dir = delta > 0 ? 1 : -1
            const v = fader.quantize(fader.displayValue + dir * fader.step)
            if (v !== fader.value) fader.edited(v)
        }

        // tinted glass card + accent wash that blooms on hover / drag
        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Theme.alpha(fader.accent, fader.active ? 0.075 : 0.035)
            border.width: 1
            border.color: Theme.alpha(fader.accent, fader.active ? 0.46 : 0.17)

            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: 13
            opacity: fader.active ? 1 : 0.55
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(fader.accent, fader.muted ? 0.14 : 0.16) }
                GradientStop { position: 0.5; color: Theme.alpha(fader.accent, 0.04) }
                GradientStop { position: 1.0; color: Theme.alpha(fader.accent, 0.0) }
            }
            Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
        }

        // icon badge at the top
        Rectangle {
            id: iconBadge

            anchors.top: parent.top
            anchors.topMargin: 7
            anchors.horizontalCenter: parent.horizontalCenter
            width: 24
            height: 24
            radius: 8
            color: Theme.alpha(fader.accent, fader.active ? 0.24 : 0.13)
            border.width: 1
            border.color: Theme.alpha(fader.accent, fader.active ? 0.55 : 0.25)

            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

            Text {
                anchors.centerIn: parent
                text: fader.icon
                color: fader.muted ? Theme.red : fader.accent
                font.family: Theme.font
                font.pixelSize: 13
            }

            MouseArea {
                id: iconMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: fader.clickableIcon ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (fader.clickableIcon) fader.iconClicked()
            }
        }

        Text {
            id: valueLabel

            anchors.top: iconBadge.bottom
            anchors.topMargin: 3
            anchors.horizontalCenter: parent.horizontalCenter
            text: fader.valueText
            color: fader.muted ? Theme.red : fader.accent
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }

        Item {
            id: gauge

            anchors.top: valueLabel.bottom
            anchors.topMargin: 6
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10

            // scale ticks behind the rail
            Repeater {
                model: Math.max(0, fader.segments - 1)
                delegate: Rectangle {
                    required property int index
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: gauge.height * (1 - (index + 1) / fader.segments)
                    width: 22
                    height: 1
                    radius: 0.5
                    color: Theme.alpha(Theme.fg, 0.07)
                }
            }

            Rectangle {
                id: track

                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                width: 6
                height: parent.height
                radius: 3
                color: Theme.alpha(Theme.fg, 0.075)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.05)
            }

            Rectangle {
                id: fill

                anchors.horizontalCenter: parent.horizontalCenter
                y: knob.y + knob.height / 2
                width: 6
                height: Math.max(0, gauge.height - y)
                radius: 3
                opacity: fader.muted ? 0.35 : 1
                gradient: Gradient {
                    GradientStop { position: 0.0; color: fader.accent }
                    GradientStop { position: 0.55; color: Theme.alpha(fader.accent, 0.82) }
                    GradientStop { position: 1.0; color: Theme.alpha(fader.accent, 0.42) }
                }
                Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
            }

            // layered halos around the knob (soft glow without blur cost)
            Rectangle {
                anchors.centerIn: knob
                width: 32
                height: 32
                radius: 16
                color: Theme.alpha(fader.accent, fader.active ? 0.10 : 0.0)
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            }
            Rectangle {
                anchors.centerIn: knob
                width: 24
                height: 24
                radius: 12
                color: Theme.alpha(fader.accent, fader.active ? 0.18 : 0.0)
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            }

            Rectangle {
                id: knob

                anchors.horizontalCenter: parent.horizontalCenter
                y: (gauge.height - height) * (1 - fader.ratio)
                width: 16
                height: 16
                radius: 8
                color: fader.accent
                border.width: 2
                border.color: Theme.alpha(Theme.bg, 0.55)
                scale: fader.dragging || fader.active ? 1.14 : 1.0

                Behavior on scale {
                    NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 4
                    height: 4
                    radius: 2
                    color: Theme.bg
                    opacity: fader.muted ? 0.55 : 0.9
                }
            }

            MouseArea {
                id: gaugeMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onPressed: (m) => {
                    fader.dragValue = fader.value
                    fader.dragging = true
                    fader.dragStarted()
                    fader.setFromY(m.y)
                }
                onPositionChanged: (m) => {
                    if (pressed) fader.setFromY(m.y)
                }
                onReleased: {
                    if (fader.dragging) {
                        fader.dragging = false
                        fader.dragEnded()
                    }
                }
                onCanceled: {
                    if (fader.dragging) {
                        fader.dragging = false
                        fader.dragEnded()
                    }
                }
                onWheel: (w) => {
                    w.accepted = true
                    fader.adjust(w.angleDelta.y)
                }
            }
        }
    }

}
