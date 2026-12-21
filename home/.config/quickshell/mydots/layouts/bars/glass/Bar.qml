// layouts/bars/glass/Bar.qml — glossy glass top bar: one continuous band
// band (no separate pill islands) with inline widget clusters.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "."
import "../../../core"
import "../../../core/panels"
import "../../../core/widgets"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: 0
    margins.left: 0
    margins.right: 0
    implicitHeight: ShellLayout.barHeight
    color: "transparent"

    readonly property var stats: SystemStats.stats
    readonly property real vol: SystemStats.vol
    readonly property bool volMuted: SystemStats.volMuted
    readonly property real micLevel: SystemStats.micLevel
    readonly property bool micMuted: SystemStats.micMuted

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    function hoverOpen(id) {
        hoverCloseTimer.stop()
        if (Panels.active === id) {
            Panels.hold = true
            return
        }
        hoverOpenTimer.panelId = id
        hoverOpenTimer.restart()
    }

    function hoverLeave(id) {
        hoverOpenTimer.stop()
        Panels.hold = false
        hoverCloseTimer.panelId = id
        hoverCloseTimer.restart()
    }

    function togglePanel(id) {
        if (Panels.active === id) Panels.close()
        else Panels.open(id)
    }

    Timer {
        id: hoverOpenTimer
        interval: 80
        property string panelId: ""
        onTriggered: Panels.open(panelId)
    }

    Timer {
        id: hoverCloseTimer
        interval: 280
        property string panelId: ""
        onTriggered: {
            if (Panels.active === panelId && !Panels.hold) Panels.close()
        }
    }

    IpcHandler {
        target: "panels"
        function toggle(id: string) { Panels.toggle(id) }
        function close() { Panels.close() }
        function state(): string { return Panels.active }
    }

    IpcHandler {
        target: "openrouter"
        function toggle() { root.togglePanel("openrouter") }
        function state(): string {
            return JSON.stringify({
                pill: orWidget.pillText,
                open: orPop.open,
                visible: orPop.open
            })
        }
    }

    // ── continuous glass band ───────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.94) }
            GradientStop { position: 0.42; color: Theme.alpha(Theme.mix(Theme.cardTop, Theme.accent, 0.10), 0.84) }
            GradientStop { position: 1.0; color: Theme.alpha(Theme.mix(Theme.surface, Theme.accent, 0.20), 0.80) }
        }
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.10)
    }

    // top gloss highlight
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 15
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.55) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
        }
    }

    // ── left cluster ────────────────────────────────────────────────────
    RowLayout {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        AeroSlot {
            id: sysSlot
            onHovered: (active) => active ? root.hoverOpen("system") : root.hoverLeave("system")
            onClicked: root.togglePanel("system")
            Battery {}
            Cpu { stats: root.stats }
            Memory { stats: root.stats }
            Temps { stats: root.stats }
            Fan { stats: root.stats }
        }

        AeroSlot {
            id: powerSlot
            onHovered: (active) => active ? root.hoverOpen("power") : root.hoverLeave("power")
            onClicked: powerWidget.cycle()
            PowerProfiles { id: powerWidget }
        }

        AeroSlot {
            id: caffeineSlot
            onHovered: (active) => active ? root.hoverOpen("caffeine") : root.hoverLeave("caffeine")
            onClicked: caffeineWidget.toggle()
            Caffeine { id: caffeineWidget }
        }

        AeroSlot {
            id: clockSlot
            onHovered: (active) => active ? root.hoverOpen("clock") : root.hoverLeave("clock")
            onClicked: root.togglePanel("clock")
            spacing: 6
            Text {
                text: Qt.formatDateTime(clock.date, "hh:mm")
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
                font.bold: true
            }
            Text {
                text: Qt.formatDateTime(clock.date, "ddd dd/MM")
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
            }
        }

        AeroSlot {
            id: mediaSlot
            onHovered: (active) => active ? root.hoverOpen("media") : root.hoverLeave("media")
            onClicked: mediaWidget.toggle()
            onWheeled: (delta) => mediaWidget.seek(delta > 0 ? 1 : -1)
            Media { id: mediaWidget }
            Cava { id: cavaWidget }
        }
    }

    // ── center: workspaces ──────────────────────────────────────────────
    AeroSlot {
        id: wsSlot
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        onHovered: (active) => active ? root.hoverOpen("workspaces") : root.hoverLeave("workspaces")
        onClicked: root.togglePanel("workspaces")

        Row {
            spacing: 5
            Repeater {
                model: Hyprland.workspaces
                delegate: Rectangle {
                    required property var modelData
                    width: 24
                    height: 24
                    radius: 12
                    color: modelData.focused
                        ? Theme.accent
                        : (modelData.active ? Theme.alpha(Theme.accent, 0.22) : Theme.alpha(Theme.fg, 0.10))
                    border.width: 1
                    border.color: modelData.focused ? Theme.alpha(Theme.cardTop, 0.85) : Theme.accentSoft

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.id
                        color: modelData.focused ? Theme.on : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.activate()
                    }
                }
            }
        }
    }

    // ── right cluster ───────────────────────────────────────────────────
    RowLayout {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        AeroSlot {
            id: orSlot
            onHovered: (active) => active ? root.hoverOpen("openrouter") : root.hoverLeave("openrouter")
            onClicked: root.togglePanel("openrouter")
            OpenRouter {
                id: orWidget
                onActivated: root.togglePanel("openrouter")
            }
        }

        AeroSlot {
            id: btSlot
            onHovered: (active) => active ? root.hoverOpen("bluetooth") : root.hoverLeave("bluetooth")
            onClicked: btWidget.openManager()
            Bluetooth { id: btWidget }
        }

        AeroSlot {
            id: quickSlot
            spacing: 8
            onHovered: (active) => active ? root.hoverOpen("quick") : root.hoverLeave("quick")
            onClicked: root.togglePanel("quick")
            Backlight { stats: root.stats }
            Volume { level: root.vol; muted: root.volMuted }
            Mic { level: root.micLevel; muted: root.micMuted }
            Updates { id: updatesWidget }
            KeybindHint {}
        }

        AeroSlot {
            id: netSlot
            onHovered: (active) => active ? root.hoverOpen("network") : root.hoverLeave("network")
            onClicked: root.togglePanel("network")
            Network { stats: root.stats }
        }

        AeroSlot {
            visible: privacy.active
            highlighted: false
            Privacy { id: privacy }
        }

        AeroSlot {
            id: traySlot
            visible: trayWidget.implicitWidth > 0
            highlighted: false
            onHovered: (active) => active ? root.hoverOpen("tray") : root.hoverLeave("tray")
            onClicked: root.togglePanel("tray")
            Tray { id: trayWidget }
        }
    }

    // ── dropdown panels ─────────────────────────────────────────────────
    AeroDrop {
        id: orPop
        panelId: "openrouter"
        targetScreen: root.screen
        anchorItem: orSlot
        panelWidth: 470
        OpenRouterPanel { widget: orWidget }
    }

    AeroDrop {
        id: sysPop
        panelId: "system"
        targetScreen: root.screen
        anchorItem: sysSlot
        panelWidth: 420
        SystemPanel { stats: root.stats }
    }

    AeroDrop {
        id: clockPop
        panelId: "clock"
        targetScreen: root.screen
        anchorItem: clockSlot
        panelWidth: 360
        ClockPanel {}
    }

    AeroDrop {
        id: mediaPop
        panelId: "media"
        targetScreen: root.screen
        anchorItem: mediaSlot
        panelWidth: 340
        MediaPanel {}
    }

    AeroDrop {
        id: netPop
        panelId: "network"
        targetScreen: root.screen
        anchorItem: netSlot
        panelWidth: 420
        NetworkPanel { stats: root.stats }
    }

    AeroDrop {
        id: powerPop
        panelId: "power"
        targetScreen: root.screen
        anchorItem: powerSlot
        panelWidth: 400
        PowerPanel { widget: powerWidget }
    }

    AeroDrop {
        id: caffPop
        panelId: "caffeine"
        targetScreen: root.screen
        anchorItem: caffeineSlot
        panelWidth: 360
        CaffeinePanel { widget: caffeineWidget }
    }

    AeroDrop {
        id: wsPop
        panelId: "workspaces"
        targetScreen: root.screen
        anchorItem: wsSlot
        panelWidth: 470
        WorkspacePanel {}
    }

    AeroDrop {
        id: btPop
        panelId: "bluetooth"
        targetScreen: root.screen
        anchorItem: btSlot
        panelWidth: 300
        BluetoothPanel { widget: btWidget }
    }

    AeroDrop {
        id: quickPop
        panelId: "quick"
        targetScreen: root.screen
        anchorItem: quickSlot
        panelWidth: 380
        QuickPanel {
            vol: root.vol
            volMuted: root.volMuted
            mic: root.micLevel
            micMuted: root.micMuted
            backlight: root.stats.backlight !== undefined && root.stats.backlight !== null
                ? root.stats.backlight : 0
            updatesLabel: updatesWidget.label
        }
    }

    AeroDrop {
        id: trayPop
        panelId: "tray"
        targetScreen: root.screen
        anchorItem: traySlot
        panelWidth: 320
        TrayPanel {}
    }
}
