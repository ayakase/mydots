// layouts/menus/controls/Menu.qml — sidebar hardware controls.
// Three tall vertical faders for display brightness, keyboard backlight and
// output volume. Uses the same lazy Loader + fade-in, blob backdrop, shared
// anchor/size morph and Physics motion as every other rail panel.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../core"

Scope {
    id: root

    readonly property int panelW: 620

    property string mode: "controls"
    property bool hosted: true

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()

    property int brightness: 100
    property int kbdLevel: 0
    property int kbdMax: 0
    property int volume: 0
    property bool volMuted: false
    property bool brightnessDragging: false
    property bool kbdDragging: false
    property bool volumeDragging: false
    property double syncHold: 0

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function syncFromStats() {
        root.kbdMax = SystemStats.kbdBacklightMax
        if (Date.now() < root.syncHold) return
        if (!root.brightnessDragging) root.brightness = SystemStats.backlight
        if (!root.kbdDragging) {
            const raw = SystemStats.kbdBacklight
            root.kbdLevel = raw < 0 ? 0 : Math.min(root.kbdMax, Math.max(0, raw))
        }
        if (!root.volumeDragging) root.volume = Math.round(SystemStats.vol * 100)
        root.volMuted = SystemStats.volMuted
    }

    function kbdLabel(level, mx) {
        if (level <= 0) return "Off"
        if (mx === 3) return ["Off", "Low", "Med", "High"][level] || (level + " / " + mx)
        return level + " / " + mx
    }

    function openWith(m, instant) {
        root.mode = "controls"
        root.syncHold = 0
        root.syncFromStats()
        if (instant === true) life.showNow()
        else life.show()
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        life.hide()
    }

    function closeNow() {
        if (!life.open && !life.shown) return
        life.reset()
        if (typeof root.surfaceClosed === "function") root.surfaceClosed()
    }

    function surfaceClosed() {
        root.brightnessDragging = false
        root.kbdDragging = false
        root.volumeDragging = false
        root.surfaceIdle()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (life.shown) root.openWith(root.mode)
    }

    SurfaceState {
        id: life
        openDuration: Motion.spatial
        closeDuration: Motion.spatial
        openEasing: Motion.spatialSpline
        closeEasing: Motion.spatialSpline
        openCurve: Motion.spatialCurve
        closeCurve: Motion.spatialCurve
        onClosed: root.surfaceClosed()
    }

    Connections {
        target: SystemStats
        function onStatsChanged() { root.syncFromStats() }
        function onVolChanged() {
            if (Date.now() >= root.syncHold && !root.volumeDragging)
                root.volume = Math.round(SystemStats.vol * 100)
        }
        function onVolMutedChanged() { root.volMuted = SystemStats.volMuted }
    }

    component FaderCard: Rectangle {
        id: card

        required property string icon
        required property string heading
        required property string subheading
        required property real value
        property real min: 0
        property real max: 100
        property real step: 1
        required property string valueText
        property color accent: Theme.accent
        property bool muted: false
        property bool showMute: false

        signal edited(real value)
        signal dragStarted()
        signal dragEnded()
        signal muteClicked()

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 20
        color: hover.hovered ? Theme.alpha(accent, 0.075) : Theme.alpha(accent, 0.045)
        border.width: 1
        border.color: hover.hovered ? Theme.alpha(accent, 0.34) : Theme.alpha(accent, 0.16)

        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

        HoverHandler { id: hover }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 9

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 11
                    color: Theme.alpha(card.accent, 0.16)
                    border.width: 1
                    border.color: Theme.alpha(card.accent, 0.28)

                    Text {
                        anchors.centerIn: parent
                        text: card.icon
                        color: card.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: card.heading
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.subheading
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1.0
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: card.showMute
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: 10
                    color: card.muted
                        ? Theme.alpha(Theme.red, 0.20)
                        : (muteHover.hovered ? Theme.alpha(Theme.fg, 0.10)
                            : Theme.alpha(Theme.fg, 0.04))
                    border.width: 1
                    border.color: card.muted ? Theme.alpha(Theme.red, 0.55) : Theme.line

                    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

                    Text {
                        anchors.centerIn: parent
                        text: card.muted ? "󰝟" : "󰕾"
                        color: card.muted ? Theme.red : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 14
                    }

                    HoverHandler { id: muteHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.muteClicked()
                    }
                }
            }

            VerticalSlider {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 180
                Layout.topMargin: 4
                Layout.bottomMargin: 4

                value: card.value
                min: card.min
                max: card.max
                step: card.step
                accent: card.accent
                muted: card.muted

                onEdited: (v) => card.edited(v)
                onDragStarted: card.dragStarted()
                onDragEnded: card.dragEnded()
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: 12
                color: Theme.alpha(card.accent, card.muted ? 0.06 : 0.11)
                border.width: 1
                border.color: Theme.alpha(card.accent, card.muted ? 0.15 : 0.26)

                Text {
                    anchors.centerIn: parent
                    text: card.valueText
                    color: card.muted ? Theme.muted : card.accent
                    font.family: Theme.font
                    font.pixelSize: 19
                    font.bold: true
                }
            }
        }
    }

    PanelWindow {
        id: win

        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-controls"
        WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            x: ShellLayout.railContentX - 2
            y: 0
            width: life.shown ? win.width - x : 0
            height: life.shown ? win.height : 0
        }

        Shortcut { enabled: life.open; sequence: "Escape"; onActivated: root.dismiss() }

        Rectangle {
            x: ShellLayout.railContentX
            y: 0
            width: parent.width - x
            height: parent.height
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        LeftPanelBackdrop {
            id: backdrop
            active: life.shown
            target: panel
        }

        Rectangle {
            id: panel

            width: ShellLayout.railPanelWidth
            height: Math.round((parent.height - ShellLayout.barInset - ShellLayout.railBorder) * 2 / 3)
            y: Math.max(ShellLayout.barInset,
                Math.min(parent.height - ShellLayout.railBorder - height,
                    ShellLayout.railAnchorY - 28))
            x: ShellLayout.railContentX - (width + 16) * (1 - life.progress)
            radius: ShellLayout.railCorner
            clip: true
            color: "transparent"

            MouseArea { anchors.fill: parent }

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: life.shown
                asynchronous: false
                opacity: life.open ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.dur(Motion.normal)
                        easing.type: Motion.enter
                    }
                }
                sourceComponent: Component {
                    Item {
                        id: contentPivot
                        x: panel.width / 2
                        y: panel.height / 2
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(
                                backdrop.physM00, backdrop.physM01, 0, 0,
                                backdrop.physM01, backdrop.physM11, 0, 0,
                                0, 0, 1, 0,
                                0, 0, 0, 1)
                        }

                        Item {
                            id: contentStage
                            x: -panel.width / 2
                            y: -panel.height / 2
                            width: panel.width
                            height: panel.height

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 22
                                spacing: 14

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 38
                                        Layout.preferredHeight: 38
                                        radius: 12
                                        color: Theme.alpha(Theme.accent, 0.16)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.accent, 0.28)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰃠"
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pixelSize: 17
                                        }
                                    }

                                    ColumnLayout {
                                        spacing: 1

                                        Text {
                                            text: "Controls"
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 16
                                            font.bold: true
                                        }
                                        Text {
                                            text: "Display & sound"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        Layout.preferredWidth: liveRow.implicitWidth + 18
                                        Layout.preferredHeight: 24
                                        radius: 8
                                        color: Theme.alpha(Theme.green, 0.10)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.green, 0.25)

                                        RowLayout {
                                            id: liveRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            Rectangle {
                                                width: 6
                                                height: 6
                                                radius: 3
                                                color: Theme.green
                                            }
                                            Text {
                                                text: "Live"
                                                color: Theme.green
                                                font.family: Theme.font
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 12

                                    FaderCard {
                                        icon: "󰃠"
                                        heading: "Brightness"
                                        subheading: "DISPLAY"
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

                                    FaderCard {
                                        visible: root.kbdMax > 0
                                        icon: "󰌌"
                                        heading: "Backlight"
                                        subheading: "KEYBOARD"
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

                                    FaderCard {
                                        icon: root.volMuted ? "󰝟" : "󰕾"
                                        heading: "Volume"
                                        subheading: "OUTPUT"
                                        accent: root.volMuted ? Theme.red : Theme.accent
                                        muted: root.volMuted
                                        showMute: true
                                        value: root.volume
                                        min: 0
                                        max: 100
                                        step: 1
                                        valueText: Math.round(root.volume) + "%"
                                        onEdited: (v) => {
                                            const n = Math.round(v)
                                            root.volume = n
                                            root.syncHold = Date.now() + 900
                                            SystemSettings.setVolume(n)
                                        }
                                        onDragStarted: root.volumeDragging = true
                                        onDragEnded: root.volumeDragging = false
                                        onMuteClicked: {
                                            root.volMuted = !root.volMuted
                                            root.syncHold = Date.now() + 900
                                            SystemSettings.toggleMute()
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "Drag or scroll to adjust · changes apply live"
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
