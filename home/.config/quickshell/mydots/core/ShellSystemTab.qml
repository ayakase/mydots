// ShellSystemTab.qml — the System page of the Super+U drawer.
//
// Quick hardware controls (screen + keyboard backlight, output/mic volume)
// plus the persisted pointer settings owned by SystemSettings. The view keeps
// local values so a slider never snaps back while the 1s SystemStats poll is
// still catching up; external changes are re-synced after a short hold.
import QtQuick
import QtQuick.Layouts
import "."

Column {
    id: root

    property bool dragging: false
    property int brightness: 50
    property int kbdLevel: 0
    property int kbdMax: 0
    property int volume: 0
    property bool volMuted: false
    property int mic: 0
    property bool micMuted: false
    property double syncHold: 0

    width: parent ? parent.width : implicitWidth
    spacing: 10

    function syncFromStats() {
        root.kbdMax = SystemStats.kbdBacklightMax
        if (Date.now() < root.syncHold) return
        if (!brightnessSlider.dragging) root.brightness = SystemStats.backlight
        if (!kbdSlider.dragging) {
            const raw = SystemStats.kbdBacklight
            root.kbdLevel = raw < 0 ? 0 : Math.min(root.kbdMax, Math.max(0, raw))
        }
        if (!volumeSlider.dragging) root.volume = Math.round(SystemStats.vol * 100)
        root.volMuted = SystemStats.volMuted
        if (!micSlider.dragging) root.mic = Math.round(SystemStats.micLevel * 100)
        root.micMuted = SystemStats.micMuted
    }

    function kbdLabel(level, mx) {
        if (level <= 0) return "Off"
        if (mx === 3) return ["Off", "Low", "Med", "High"][level] || level + " / " + mx
        return level + " / " + mx
    }

    function speedLabel(v) { return (1 + v).toFixed(2) + "×" }
    function scrollLabel(v) { return Number(v).toFixed(1) + "×" }

    Component.onCompleted: root.syncFromStats()

    Connections {
        target: SystemStats
        function onStatsChanged() { root.syncFromStats() }
        function onVolChanged() {
            if (Date.now() >= root.syncHold && !volumeSlider.dragging)
                root.volume = Math.round(SystemStats.vol * 100)
        }
        function onVolMutedChanged() { root.volMuted = SystemStats.volMuted }
        function onMicLevelChanged() {
            if (Date.now() >= root.syncHold && !micSlider.dragging)
                root.mic = Math.round(SystemStats.micLevel * 100)
        }
        function onMicMutedChanged() { root.micMuted = SystemStats.micMuted }
    }

    // ── DISPLAY ──────────────────────────────────────────────────────
    RowLayout {
        width: parent.width
        height: 14
        spacing: 8

        Text {
            text: "DISPLAY"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.4
        }
        Text {
            Layout.fillWidth: true
            text: "screen · keyboard backlight"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 9
            horizontalAlignment: Text.AlignRight
        }
    }

    Rectangle {
        width: parent.width
        height: displayCol.implicitHeight + 24
        radius: 14
        color: Theme.alpha(Theme.fg, 0.03)
        border.width: 1
        border.color: Theme.line

        Column {
            id: displayCol

            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            SliderRow {
                id: brightnessSlider

                width: parent.width
                icon: "󰃠"
                label: "Screen brightness"
                value: root.brightness
                min: 1
                max: 100
                step: 1
                accent: Theme.yellow
                valueText: Math.round(root.brightness) + "%"
                onEdited: (v) => {
                    root.brightness = Math.round(v)
                    root.syncHold = Date.now() + 900
                    SystemSettings.setBacklight(v)
                }
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }

            SliderRow {
                id: kbdSlider

                width: parent.width
                visible: root.kbdMax > 0
                icon: "󰌌"
                label: "Keyboard backlight"
                value: root.kbdLevel
                min: 0
                max: Math.max(1, root.kbdMax)
                step: 1
                accent: Theme.teal
                valueText: root.kbdLabel(Math.round(root.kbdLevel), root.kbdMax)
                onEdited: (v) => {
                    const n = Math.round(v)
                    root.kbdLevel = n
                    root.syncHold = Date.now() + 900
                    SystemSettings.setKbdBacklight(n)
                }
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }
        }
    }

    // ── SOUND ────────────────────────────────────────────────────────
    RowLayout {
        width: parent.width
        height: 14
        spacing: 8

        Text {
            text: "SOUND"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.4
        }
        Text {
            Layout.fillWidth: true
            text: "output · microphone"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 9
            horizontalAlignment: Text.AlignRight
        }
    }

    Rectangle {
        width: parent.width
        height: soundCol.implicitHeight + 24
        radius: 14
        color: Theme.alpha(Theme.fg, 0.03)
        border.width: 1
        border.color: Theme.line

        Column {
            id: soundCol

            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            SliderRow {
                id: volumeSlider

                width: parent.width
                icon: root.volMuted ? "󰝟" : "󰕾"
                label: "Output volume"
                value: root.volume
                min: 0
                max: 100
                step: 1
                accent: Theme.accent
                valueText: Math.round(root.volume) + "%"
                buttonIcon: root.volMuted ? "󰝟" : "󰕾"
                buttonActive: root.volMuted
                onEdited: (v) => {
                    root.volume = Math.round(v)
                    root.syncHold = Date.now() + 900
                    SystemSettings.setVolume(v)
                }
                onButtonClicked: {
                    root.volMuted = !root.volMuted
                    root.syncHold = Date.now() + 900
                    SystemSettings.toggleMute()
                }
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }

            SliderRow {
                id: micSlider

                width: parent.width
                icon: root.micMuted ? "󰍭" : "󰍬"
                label: "Microphone"
                value: root.mic
                min: 0
                max: 100
                step: 1
                accent: Theme.teal
                valueText: Math.round(root.mic) + "%"
                buttonIcon: root.micMuted ? "󰍭" : "󰍬"
                buttonActive: root.micMuted
                onEdited: (v) => {
                    root.mic = Math.round(v)
                    root.syncHold = Date.now() + 900
                    SystemSettings.setMic(v)
                }
                onButtonClicked: {
                    root.micMuted = !root.micMuted
                    root.syncHold = Date.now() + 900
                    SystemSettings.toggleMicMute()
                }
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }
        }
    }

    // ── POINTER ──────────────────────────────────────────────────────
    RowLayout {
        width: parent.width
        height: 14
        spacing: 8

        Text {
            text: "POINTER"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.4
        }
        Text {
            Layout.fillWidth: true
            text: "mouse · touchpad"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 9
            horizontalAlignment: Text.AlignRight
        }
    }

    Rectangle {
        width: parent.width
        height: pointerCol.implicitHeight + 24
        radius: 14
        color: Theme.alpha(Theme.fg, 0.03)
        border.width: 1
        border.color: Theme.line

        Column {
            id: pointerCol

            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            SliderRow {
                id: mouseSlider

                width: parent.width
                icon: "󰍽"
                label: "Mouse speed"
                value: SystemSettings.mouseSpeed
                min: -0.5
                max: 1.0
                step: 0.05
                accent: Theme.accent
                valueText: root.speedLabel(SystemSettings.mouseSpeed)
                onEdited: (v) => SystemSettings.setMouseSpeed(v)
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }

            SliderRow {
                id: touchpadSpeedSlider

                width: parent.width
                visible: SystemSettings.touchpadAvailable
                icon: "󰍽"
                label: "Touchpad speed"
                value: SystemSettings.touchpadSpeed
                min: -0.5
                max: 1.0
                step: 0.05
                accent: Theme.teal
                valueText: root.speedLabel(SystemSettings.touchpadSpeed)
                onEdited: (v) => SystemSettings.setTouchpadSpeed(v)
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }

            SliderRow {
                id: touchpadScrollSlider

                width: parent.width
                visible: SystemSettings.touchpadAvailable
                icon: "󱐋"
                label: "Touchpad scroll"
                value: SystemSettings.touchpadScroll
                min: 0.2
                max: 3.0
                step: 0.1
                accent: Theme.teal
                valueText: root.scrollLabel(SystemSettings.touchpadScroll)
                onEdited: (v) => SystemSettings.setTouchpadScroll(v)
                onDragStarted: root.dragging = true
                onDragEnded: root.dragging = false
            }

            RowLayout {
                width: parent.width
                spacing: 6
                visible: SystemSettings.touchpadAvailable

                ToggleChip {
                    label: "Natural scroll"
                    on: SystemSettings.touchpadNatural
                    onToggled: SystemSettings.setTouchpadNatural(!SystemSettings.touchpadNatural)
                }
                ToggleChip {
                    label: "Tap to click"
                    on: SystemSettings.touchpadTap
                    onToggled: SystemSettings.setTouchpadTap(!SystemSettings.touchpadTap)
                }
                Item { Layout.fillWidth: true }
            }

            Text {
                width: parent.width
                visible: !SystemSettings.touchpadAvailable
                text: "No touchpad detected"
                color: Theme.dim
                font.family: Theme.font
                font.pixelSize: 10
            }
        }
    }

    Text {
        width: parent.width
        text: "Changes apply live · pointer settings saved to system.json"
        color: Theme.dim
        font.family: Theme.font
        font.pixelSize: 9
        wrapMode: Text.Wrap
    }

    Item { width: 1; height: 2 }
}
