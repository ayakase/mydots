// ShellSystemTab.qml — the System page of the Super+U drawer.
//
// Quick hardware controls (screen + keyboard backlight, Aura keyboard
// lighting, output/mic volume) plus the persisted pointer settings owned by
// SystemSettings. The view keeps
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
    readonly property var auraControls: {
        if (!Aura.available) return []
        const out = ["auraMode"]
        if (Aura.usesColour) out.push("auraColour")
        if (Aura.usesColour2) out.push("auraColour2")
        if (Aura.usesSpeed) out.push("auraSpeed")
        if (Aura.usesDirection) out.push("auraDirection")
        return out
    }
    readonly property var sectionIds: Aura.available
        ? ["display", "aura", "sound", "pointer"]
        : ["display", "sound", "pointer"]
    readonly property string sectionId: root.sectionIds[root.sectionIndex] || "display"
    readonly property int auraSection: root.sectionIds.indexOf("aura")
    readonly property var currentControls: {
        if (root.sectionId === "display") return root.displayControls
        if (root.sectionId === "aura") return root.auraControls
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

    function focusAuraControl(id) {
        if (root.auraSection < 0) return
        root.sectionIndex = root.auraSection
        const i = root.auraControls.indexOf(id)
        root.controlIndex = i >= 0 ? i : 0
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
        else if (id === "auraMode") Aura.cycleMode(delta > 0 ? 1 : -1)
        else if (id === "auraColour") Aura.cycleColour(delta > 0 ? 1 : -1, false)
        else if (id === "auraColour2") Aura.cycleColour(delta > 0 ? 1 : -1, true)
        else if (id === "auraSpeed") Aura.cycleSpeed(delta > 0 ? 1 : -1)
        else if (id === "auraDirection") Aura.cycleDirection(delta > 0 ? 1 : -1)
    }

    function activate() {
        const id = root.focusedId
        if (id === "volume") SystemSettings.toggleMute()
        else if (id === "mic") SystemSettings.toggleMicMute()
        else if (id === "natural") SystemSettings.setTouchpadNatural(!SystemSettings.touchpadNatural)
        else if (id === "tap") SystemSettings.setTouchpadTap(!SystemSettings.touchpadTap)
        else if (id === "auraMode") Aura.cycleMode(1)
        else if (id === "auraColour") Aura.cycleColour(1, false)
        else if (id === "auraColour2") Aura.cycleColour(1, true)
        else if (id === "auraSpeed") Aura.cycleSpeed(1)
        else if (id === "auraDirection") Aura.cycleDirection(1)
    }

    function sectionAnchor() {
        if (root.sectionId === "display") return displayHead
        if (root.sectionId === "aura") return auraHead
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

    onActiveChanged: {
        if (root.active) Aura.refresh()
    }

    Connections {
        target: Aura
        function onAvailableChanged() {
            Qt.callLater(function() {
                const n = root.sectionIds.length
                if (root.sectionIndex >= n) root.sectionIndex = Math.max(0, n - 1)
                root.clampControl()
            })
        }
        function onModeKeyChanged() {
            if (root.sectionId === "aura") Qt.callLater(root.clampControl)
        }
    }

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


    // ── AURA ────────────────────────────────────────────────────────
    RowLayout {
        id: auraHead
        visible: Aura.available
        width: parent.width
        height: 14
        spacing: 8

        Text {
            text: "AURA"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.4
        }
        Item { Layout.fillWidth: true }
        Text {
            text: Aura.modeLabel
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }
    }

    Rectangle {
        visible: Aura.available
        width: parent.width
        height: visible ? auraCol.implicitHeight + 24 : 0
        radius: 14
        color: Theme.alpha(Theme.fg, 0.03)
        border.width: 1
        border.color: Theme.line

        Column {
            id: auraCol

            x: 12
            y: 12
            width: parent.width - 24
            spacing: 10

            Row {
                id: auraModeRow

                width: parent.width
                spacing: 6

                Repeater {
                    model: Aura.modes

                    delegate: OptionChip {
                        required property var modelData

                        width: (auraModeRow.width - 6 * Math.max(0, Aura.modes.length - 1))
                            / Math.max(1, Aura.modes.length)
                        label: modelData.label
                        on: Aura.mode === modelData.id
                        focused: root.focusedId === "auraMode" && on
                        onClicked: {
                            root.focusAuraControl("auraMode")
                            Aura.setMode(modelData.id)
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesColour
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Colour"
                        color: root.focusedId === "auraColour" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: String(Aura.colour1).toUpperCase()
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: Aura.swatches

                        delegate: Rectangle {
                            id: auraDot

                            required property var modelData

                            readonly property bool on: String(Aura.colour1).toLowerCase()
                                === String(auraDot.modelData).toLowerCase()
                            readonly property bool focused: root.focusedId === "auraColour"
                                && auraDot.on
                            readonly property bool hot: auraDot.focused
                                || auraDotMouse.containsMouse

                            width: 20
                            height: 20
                            radius: 6
                            color: auraDot.modelData
                            border.width: 1
                            border.color: auraDot.on ? Theme.fg : Theme.line

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: 9
                                visible: auraDot.on || auraDot.hot
                                color: "transparent"
                                border.width: auraDot.hot ? 1.5 : 1
                                border.color: auraDot.hot ? Theme.accent : Theme.accentSoft
                            }

                            MouseArea {
                                id: auraDotMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.focusAuraControl("auraColour")
                                    Aura.setColour(auraDot.modelData)
                                }
                            }
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesColour2
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Colour 2"
                        color: root.focusedId === "auraColour2" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: String(Aura.colour2).toUpperCase()
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: Aura.swatches2

                        delegate: Rectangle {
                            id: auraDot2

                            required property var modelData

                            readonly property bool on: String(Aura.colour2).toLowerCase()
                                === String(auraDot2.modelData).toLowerCase()
                            readonly property bool focused: root.focusedId === "auraColour2"
                                && auraDot2.on
                            readonly property bool hot: auraDot2.focused
                                || auraDot2Mouse.containsMouse

                            width: 20
                            height: 20
                            radius: 6
                            color: auraDot2.modelData
                            border.width: 1
                            border.color: auraDot2.on ? Theme.fg : Theme.line

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: 9
                                visible: auraDot2.on || auraDot2.hot
                                color: "transparent"
                                border.width: auraDot2.hot ? 1.5 : 1
                                border.color: auraDot2.hot ? Theme.accent : Theme.accentSoft
                            }

                            MouseArea {
                                id: auraDot2Mouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.focusAuraControl("auraColour2")
                                    Aura.setColour2(auraDot2.modelData)
                                }
                            }
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesSpeed
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Speed"
                        color: root.focusedId === "auraSpeed" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: Aura.speedLabel
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Row {
                    id: auraSpeedRow

                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: Aura.speedOptions

                        delegate: OptionChip {
                            required property var modelData

                            width: (auraSpeedRow.width
                                - 6 * Math.max(0, Aura.speedOptions.length - 1))
                                / Math.max(1, Aura.speedOptions.length)
                            label: modelData.label
                            on: Aura.speed === modelData.key
                            focused: root.focusedId === "auraSpeed" && on
                            onClicked: {
                                root.focusAuraControl("auraSpeed")
                                Aura.setSpeed(modelData.key)
                            }
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesDirection
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Direction"
                        color: root.focusedId === "auraDirection" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: Aura.directionLabel
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Row {
                    id: auraDirRow

                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: Aura.directionOptions

                        delegate: OptionChip {
                            required property var modelData

                            width: (auraDirRow.width
                                - 6 * Math.max(0, Aura.directionOptions.length - 1))
                                / Math.max(1, Aura.directionOptions.length)
                            label: modelData.label
                            on: Aura.direction === modelData.key
                            focused: root.focusedId === "auraDirection" && on
                            onClicked: {
                                root.focusAuraControl("auraDirection")
                                Aura.setDirection(modelData.key)
                            }
                        }
                    }
                }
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
