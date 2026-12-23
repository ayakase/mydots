// layouts/bars/scoop/Bar.qml — Waybar-style unified top bar.
//
// One continuous full-width band split into left / centre / right sections
// with slim separators. The signature detail is the pair of concave,
// scooped bottom corners: instead of a convex border-radius, a quarter-circle
// is cut inward from each bottom corner, so the band is full width at the
// screen edge and narrows by `scoop` at its bottom edge.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../glass"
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
    implicitHeight: 42
    color: "transparent"

    readonly property real bandHeight: 42
    readonly property real scoop: 18
    readonly property real edgeInset: scoop + 8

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
        interval: Motion.hoverIn
        property string panelId: ""
        onTriggered: Panels.open(panelId)
    }

    Timer {
        id: hoverCloseTimer
        interval: Motion.hoverOut
        property string panelId: ""
        onTriggered: {
            if (Panels.active === panelId && !Panels.hold) Panels.close()
        }
    }



    // ── band with concave bottom corners ───────────────────────────────
    // Path: top-left → top-right → right edge down to (W, H-r) → quarter
    // circle centered at (W, H) curving inward to (W-r, H) → bottom edge →
    // quarter circle centered at (0, H) curving inward to (0, H-r) → up.
    Shape {
        id: band

        anchors.fill: parent

        ShapePath {
            id: bandPath

            fillColor: Theme.bg
            strokeColor: Theme.line
            strokeWidth: 1
            joinStyle: ShapePath.RoundJoin

            readonly property real w: band.width
            readonly property real h: band.height
            readonly property real r: root.scoop

            startX: 0
            startY: 0

            PathLine { x: bandPath.w; y: 0 }
            PathLine { x: bandPath.w; y: bandPath.h - bandPath.r }
            PathArc {
                x: bandPath.w - bandPath.r
                y: bandPath.h
                radiusX: bandPath.r
                radiusY: bandPath.r
                direction: PathArc.Counterclockwise
            }
            PathLine { x: bandPath.r; y: bandPath.h }
            PathArc {
                x: 0
                y: bandPath.h - bandPath.r
                radiusX: bandPath.r
                radiusY: bandPath.r
                direction: PathArc.Counterclockwise
            }
            PathLine { x: 0; y: 0 }
        }
    }

    // ── left section: system · power · caffeine · media ────────────────
    RowLayout {
        anchors.left: parent.left
        anchors.leftMargin: root.edgeInset
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        AeroSlot {
            id: sysSlot
            onHovered: (active) => active ? root.hoverOpen("system") : root.hoverLeave("system")
            onClicked: root.togglePanel("system")
            spacing: 10
            Battery {}
            Cpu { stats: root.stats }
            Memory { stats: root.stats }
            Temps { stats: root.stats }
            Fan { stats: root.stats }
        }

        Rectangle {
            width: 1
            height: 16
            color: Theme.alpha(Theme.fg, 0.14)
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

        Rectangle {
            width: 1
            height: 16
            color: Theme.alpha(Theme.fg, 0.14)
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

    // ── centre section: workspaces ─────────────────────────────────────
    AeroSlot {
        id: wsSlot
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        onHovered: (active) => active ? root.hoverOpen("workspaces") : root.hoverLeave("workspaces")
        onClicked: root.togglePanel("workspaces")
        WorkspacePills {}
    }

    // ── right section: clock · media/status · quick · network ──────────
    RowLayout {
        anchors.right: parent.right
        anchors.rightMargin: root.edgeInset
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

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

        Rectangle {
            width: 1
            height: 16
            color: Theme.alpha(Theme.fg, 0.14)
        }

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

        Rectangle {
            width: 1
            height: 16
            color: Theme.alpha(Theme.fg, 0.14)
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

        Rectangle {
            width: 1
            height: 16
            color: Theme.alpha(Theme.fg, 0.14)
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

    // ── dropdown panels (reuse the shared glass dropdown lifecycle) ────
    AeroDrop {
        id: orPop
        panelId: "openrouter"
        targetScreen: root.screen
        anchorItem: orSlot
        barBottom: root.bandHeight
        panelWidth: 470
        OpenRouterPanel { widget: orWidget }
    }

    AeroDrop {
        id: sysPop
        panelId: "system"
        targetScreen: root.screen
        anchorItem: sysSlot
        barBottom: root.bandHeight
        panelWidth: 420
        SystemPanel { stats: root.stats }
    }

    AeroDrop {
        id: clockPop
        panelId: "clock"
        targetScreen: root.screen
        anchorItem: clockSlot
        barBottom: root.bandHeight
        panelWidth: 360
        ClockPanel {}
    }

    AeroDrop {
        id: mediaPop
        panelId: "media"
        targetScreen: root.screen
        anchorItem: mediaSlot
        barBottom: root.bandHeight
        panelWidth: 340
        MediaPanel {}
    }

    AeroDrop {
        id: netPop
        panelId: "network"
        targetScreen: root.screen
        anchorItem: netSlot
        barBottom: root.bandHeight
        panelWidth: 420
        NetworkPanel { stats: root.stats }
    }

    AeroDrop {
        id: powerPop
        panelId: "power"
        targetScreen: root.screen
        anchorItem: powerSlot
        barBottom: root.bandHeight
        panelWidth: 400
        PowerPanel { widget: powerWidget }
    }

    AeroDrop {
        id: caffPop
        panelId: "caffeine"
        targetScreen: root.screen
        anchorItem: caffeineSlot
        barBottom: root.bandHeight
        panelWidth: 360
        CaffeinePanel { widget: caffeineWidget }
    }

    AeroDrop {
        id: wsPop
        panelId: "workspaces"
        targetScreen: root.screen
        anchorItem: wsSlot
        barBottom: root.bandHeight
        panelWidth: 470
        WorkspacePanel {}
    }

    AeroDrop {
        id: btPop
        panelId: "bluetooth"
        targetScreen: root.screen
        anchorItem: btSlot
        barBottom: root.bandHeight
        panelWidth: 300
        BluetoothPanel { widget: btWidget }
    }

    AeroDrop {
        id: quickPop
        panelId: "quick"
        targetScreen: root.screen
        anchorItem: quickSlot
        barBottom: root.bandHeight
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
        barBottom: root.bandHeight
        panelWidth: 320
        TrayPanel {}
    }
}
