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

    property Item tipOwner: null
    property real tipY: 0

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

    function showTip(fader) {
        root.tipOwner = fader
        root.tipY = fader.mapToItem(null, fader.width / 2, fader.height / 2).y
    }

    function hideTip(fader) {
        if (root.tipOwner === fader) root.tipOwner = null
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

        Rectangle {
            id: faderDock

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 46
            Layout.preferredHeight: 280
            radius: 14
            color: Theme.alpha(Theme.fg, 0.032)
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.065)

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 2

                RailFader {
                    width: 13
                    height: parent.height
                    icon: "󰃠"
                    accent: Theme.yellow
                    value: root.brightness
                    min: 1
                    max: 100
                    step: 1
                    tipText: Math.round(root.brightness) + "%"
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
                    width: 13
                    height: parent.height
                    icon: "󰌌"
                    accent: Theme.teal
                    value: root.kbdLevel
                    min: 0
                    max: Math.max(1, root.kbdMax)
                    step: 1
                    tipText: root.kbdLabel(Math.round(root.kbdLevel), root.kbdMax)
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
                    width: 13
                    height: parent.height
                    icon: root.volMuted ? "󰝟" : "󰕾"
                    accent: root.volMuted ? Theme.red : Theme.accent
                    muted: root.volMuted
                    clickableIcon: true
                    value: root.volume
                    min: 0
                    max: 100
                    step: 1
                    tipText: Math.round(root.volume) + "%"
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
        }

        Item { Layout.fillHeight: true }

        RailButton { icon: "󰐥"; id: "power" }
    }

    // value bubble shown beside the bar while hovering/dragging a fader
    Rectangle {
        id: valueTip

        visible: root.tipOwner !== null
        x: ShellLayout.railWidth + 8
        y: Math.max(ShellLayout.barInset, Math.min(root.height - ShellLayout.railBorder - height,
            root.tipY - height / 2))
        width: tipRow.implicitWidth + 18
        height: 28
        radius: 9
        color: Theme.surface
        border.width: 1
        border.color: Theme.alpha(root.tipOwner ? root.tipOwner.accent : Theme.accent, 0.45)
        z: 100

        Row {
            id: tipRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: root.tipOwner ? root.tipOwner.icon : ""
                color: root.tipOwner ? root.tipOwner.accent : Theme.accent
                font.family: Theme.font
                font.pixelSize: 12
            }
            Text {
                text: root.tipOwner ? root.tipOwner.tipText : ""
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
        }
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
    // ── tiny vertical fader embedded in the sidebar ─────────────────────
    component RailFader: Item {
        id: fader

        required property string icon
        required property string tipText
        required property real value
        property real min: 0
        property real max: 100
        property real step: 1
        property color accent: Theme.accent
        property bool muted: false
        property bool clickableIcon: false
        property bool dragging: false
        property real dragValue: value

        readonly property real displayValue: fader.dragging ? fader.dragValue : fader.value
        readonly property real ratio: Math.max(0, Math.min(1,
            (fader.displayValue - fader.min) / Math.max(0.0001, fader.max - fader.min)))
        readonly property real knobSize: 11
        readonly property bool active: trackMouse.containsMouse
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
            const trackH = Math.max(1, fader.height - 18)
            const usable = Math.max(1, trackH - fader.knobSize)
            const t = 1 - Math.max(0, Math.min(1, (y - fader.knobSize / 2) / usable))
            const v = fader.quantize(fader.min + t * (fader.max - fader.min))
            fader.dragValue = v
            if (v !== fader.value) fader.edited(v)
        }

        function adjust(delta) {
            const dir = delta > 0 ? 1 : -1
            const v = fader.quantize(fader.displayValue + dir * fader.step)
            if (v !== fader.value) fader.edited(v)
        }

        Text {
            id: iconText

            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            height: 16
            verticalAlignment: Text.AlignVCenter
            text: fader.icon
            color: fader.active ? fader.accent
                : (fader.muted ? Theme.alpha(Theme.red, 0.85) : Theme.muted)
            font.family: Theme.font
            font.pixelSize: 11

            Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        }

        Rectangle {
            id: track

            anchors.horizontalCenter: parent.horizontalCenter
            y: 18
            width: 4
            height: Math.max(1, parent.height - 18)
            radius: 2
            color: Theme.alpha(Theme.fg, 0.08)
        }

        Rectangle {
            id: fill

            anchors.horizontalCenter: parent.horizontalCenter
            y: knob.y + knob.height / 2
            width: 4
            height: Math.max(0, parent.height - y)
            radius: 2
            opacity: fader.muted ? 0.35 : 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: fader.accent }
                GradientStop { position: 1.0; color: Theme.alpha(fader.accent, 0.45) }
            }
            Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }
        }

        Rectangle {
            id: knob

            anchors.horizontalCenter: parent.horizontalCenter
            y: 18 + (parent.height - 18 - height) * (1 - fader.ratio)
            width: fader.knobSize
            height: fader.knobSize
            radius: fader.knobSize / 2
            color: Theme.bg
            border.width: 2
            border.color: fader.accent
            scale: fader.dragging || fader.active ? 1.18 : 1.0

            Behavior on scale {
                NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 3
                height: 3
                radius: 1.5
                color: fader.accent
                opacity: fader.muted ? 0.4 : 1
            }
        }

        MouseArea {
            id: iconMouse

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 16
            hoverEnabled: true
            cursorShape: fader.clickableIcon ? Qt.PointingHandCursor : Qt.ArrowCursor

            onEntered: root.showTip(fader)
            onExited: if (!fader.dragging) root.hideTip(fader)
            onClicked: if (fader.clickableIcon) fader.iconClicked()
        }

        MouseArea {
            id: trackMouse

            anchors.top: parent.top
            anchors.topMargin: 18
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onEntered: root.showTip(fader)
            onExited: if (!fader.dragging) root.hideTip(fader)
            onPressed: (m) => {
                fader.dragValue = fader.value
                fader.dragging = true
                fader.dragStarted()
                root.showTip(fader)
                fader.setFromY(m.y)
            }
            onPositionChanged: (m) => {
                if (pressed) fader.setFromY(m.y)
            }
            onReleased: {
                if (fader.dragging) {
                    fader.dragging = false
                    fader.dragEnded()
                    if (!trackMouse.containsMouse) root.hideTip(fader)
                }
            }
            onCanceled: {
                if (fader.dragging) {
                    fader.dragging = false
                    fader.dragEnded()
                    if (!trackMouse.containsMouse) root.hideTip(fader)
                }
            }
            onWheel: (w) => {
                w.accepted = true
                root.showTip(fader)
                fader.adjust(w.angleDelta.y)
            }
        }
    }

}
