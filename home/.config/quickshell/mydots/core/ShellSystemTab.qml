// ShellSystemTab.qml — system controls embedded in the quick settings panel.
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
    property bool active: false
    property int sectionIndex: 0
    property int controlIndex: 0
    property int brightness: 50
    property int kbdLevel: 0
    property int kbdMax: 0
    property int volume: 0
    property bool volMuted: false
    property int mic: 0
    property bool micMuted: false
    property double syncHold: 0

    readonly property var displayControls: root.kbdMax > 0 ? ["brightness", "kbd"] : ["brightness"]
    readonly property var soundControls: ["volume", "mic"]
    readonly property var pointerControls: SystemSettings.touchpadAvailable
        ? ["mouse", "touchpad", "scroll", "natural", "tap"]
        : ["mouse"]
    readonly property var sectionIds: ["display", "sound", "pointer"]
    readonly property string sectionId: root.sectionIds[root.sectionIndex] || "display"
    readonly property var currentControls: {
        if (root.sectionId === "display") return root.displayControls
        if (root.sectionId === "sound") return root.soundControls
        if (root.sectionId === "pointer") return root.pointerControls
        return []
    }
    readonly property string focusedId: root.active
        && root.controlIndex >= 0 && root.controlIndex < root.currentControls.length
        ? root.currentControls[root.controlIndex] : ""

    width: parent ? parent.width : implicitWidth
    spacing: 10

    function clampControl() {
        const n = root.currentControls.length
        if (n <= 0) {
            root.controlIndex = 0
            return
        }
        root.controlIndex = Math.max(0, Math.min(n - 1, root.controlIndex))
    }

    function resetFocus(section) {
        const n = root.sectionIds.length
        root.sectionIndex = Math.max(0, Math.min(Math.max(0, n - 1),
            section === undefined ? 0 : section))
        root.controlIndex = 0
        root.clampControl()
    }

    function nextSection(delta) {
        const n = root.sectionIds.length
        root.sectionIndex = ((root.sectionIndex + delta) % n + n) % n
        root.controlIndex = 0
        root.clampControl()
    }

    function moveControl(delta) {
        const n = root.currentControls.length
        if (n <= 0) return
        root.controlIndex = ((root.controlIndex + delta) % n + n) % n
    }

    function adjust(delta, mode) {
        const id = root.focusedId
        const m = mode || "normal"
        if (id === "brightness") brightnessSlider.adjust(delta, m)
        else if (id === "kbd") kbdSlider.adjust(delta, m)
        else if (id === "volume") volumeSlider.adjust(delta, m)
        else if (id === "mic") micSlider.adjust(delta, m)
        else if (id === "mouse") mouseSlider.adjust(delta, m)
        else if (id === "touchpad") touchpadSpeedSlider.adjust(delta, m)
        else if (id === "scroll") touchpadScrollSlider.adjust(delta, m)
        else if (id === "natural") SystemSettings.setTouchpadNatural(!SystemSettings.touchpadNatural)
        else if (id === "tap") SystemSettings.setTouchpadTap(!SystemSettings.touchpadTap)
    }

    function activate() {
        const id = root.focusedId
        if (id === "volume") SystemSettings.toggleMute()
        else if (id === "mic") SystemSettings.toggleMicMute()
        else if (id === "natural") SystemSettings.setTouchpadNatural(!SystemSettings.touchpadNatural)
        else if (id === "tap") SystemSettings.setTouchpadTap(!SystemSettings.touchpadTap)
    }

    function sectionAnchor() {
        if (root.sectionId === "display") return displayHead
        if (root.sectionId === "sound") return soundHead
        return pointerHead
    }

    function syncFromStats() {
        root.kbdMax = SystemStats.kbdBacklightMax
        root.clampControl()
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
        id: displayHead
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
                focused: root.focusedId === "brightness"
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
                focused: root.focusedId === "kbd"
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
        id: soundHead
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
                focused: root.focusedId === "volume"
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
                focused: root.focusedId === "mic"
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
        id: pointerHead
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
                focused: root.focusedId === "mouse"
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
                focused: root.focusedId === "touchpad"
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
                focused: root.focusedId === "scroll"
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
                    focused: root.focusedId === "natural"
                    onToggled: SystemSettings.setTouchpadNatural(!SystemSettings.touchpadNatural)
                }
                ToggleChip {
                    label: "Tap to click"
                    on: SystemSettings.touchpadTap
                    focused: root.focusedId === "tap"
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
}
