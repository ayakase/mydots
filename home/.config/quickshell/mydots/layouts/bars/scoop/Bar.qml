// layouts/bars/scoop/Bar.qml — the top bar (single kept variant).
//
// Self-contained bar family: the full-window blob surface, bar slots, dropdown
// hosts, physics, widgets and detail panels all live in this folder so another
// bar variant can be copy-pasted from here without sharing panel code.
// One full-screen layer window holds a Caelestia-style merged SDF background
// (BlobBackdrop) for the continuous band plus its open dropdown blobs, with the
// bar widgets and panel content layered above it.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "."
import "panels"
import "widgets"
import "../../../core"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins.top: 0
    margins.bottom: 0
    margins.left: 0
    margins.right: 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-morph"

    readonly property real bandHeight: 42
    readonly property real edgeInset: 20

    // the open panel (or null) for the window input mask
    property Item activeDrop: null
    function refreshActiveDrop() {
        const list = dropLayer ? dropLayer.children : []
        root.activeDrop = null
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].panelId === Panels.active) {
                root.activeDrop = list[i]
                break
            }
        }
    }
    Connections {
        target: Panels
        function onActiveChanged() { root.refreshActiveDrop() }
    }
    Component.onCompleted: Qt.callLater(root.refreshActiveDrop)

    mask: Region {
        x: 0
        y: 0
        width: root.width
        height: root.bandHeight
        Region {
            x: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobX : 0
            y: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobY : root.bandHeight
            width: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobW : 0
            height: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobH : 0
        }
    }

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



    // ── one merged blob background: bar + any open panel(s) ────────────
    BlobBackdrop {
        id: backdrop

        anchors.fill: parent
        dropLayer: dropLayer
        busy: Panels.busy
        barHeight: root.bandHeight
        barRadius: 14
        panelRadius: 28
        smoothing: 20
        borderWidth: 1
        fillColor: Theme.bg
        borderColor: Theme.line
    }

    // ── bar widgets live inside the top band strip ─────────────────────
    Item {
        id: barContent

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.bandHeight

    // ── left section: system · power · caffeine · media ────────────────
    RowLayout {
        anchors.left: parent.left
        anchors.leftMargin: root.edgeInset
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        BandSlot {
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

        BandSlot {
            id: powerSlot
            onHovered: (active) => active ? root.hoverOpen("power") : root.hoverLeave("power")
            onClicked: powerWidget.cycle()
            PowerProfiles { id: powerWidget }
        }

        BandSlot {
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

        BandSlot {
            id: mediaSlot
            onHovered: (active) => active ? root.hoverOpen("media") : root.hoverLeave("media")
            onClicked: mediaWidget.toggle()
            onWheeled: (delta) => mediaWidget.seek(delta > 0 ? 1 : -1)
            Media { id: mediaWidget }
            Cava { id: cavaWidget }
        }

        Rectangle {
            width: 1
            height: 16
            color: Theme.alpha(Theme.fg, 0.14)
        }

        // click-only: opens the full-width bottom wallpaper carousel
        BandSlot {
            id: wallpaperSlot
            onClicked: root.togglePanel("wallpaper")
            Text {
                text: "󰸉"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 13
            }
        }
    }

    // ── centre section: workspaces ─────────────────────────────────────
    BandSlot {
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

        BandSlot {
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

        BandSlot {
            id: orSlot
            onHovered: (active) => active ? root.hoverOpen("openrouter") : root.hoverLeave("openrouter")
            onClicked: root.togglePanel("openrouter")
            OpenRouter {
                id: orWidget
                onActivated: root.togglePanel("openrouter")
            }
        }

        BandSlot {
            id: ocSlot
            onHovered: (active) => active ? root.hoverOpen("opencode") : root.hoverLeave("opencode")
            onClicked: root.togglePanel("opencode")
            OpenCode {
                id: ocWidget
                onActivated: root.togglePanel("opencode")
            }
        }

        BandSlot {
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

        BandSlot {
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

        BandSlot {
            id: netSlot
            onHovered: (active) => active ? root.hoverOpen("network") : root.hoverLeave("network")
            onClicked: root.togglePanel("network")
            Network { stats: root.stats }
        }

        BandSlot {
            visible: privacy.active
            highlighted: false
            Privacy { id: privacy }
        }

        BandSlot {
            id: traySlot
            visible: trayWidget.implicitWidth > 0
            highlighted: false
            onHovered: (active) => active ? root.hoverOpen("tray") : root.hoverLeave("tray")
            onClicked: root.togglePanel("tray")
            Tray { id: trayWidget }
        }
    }

    }

    // ── dropdown panels (owned by this bar family) ─────────────────────
    Item {
        id: dropLayer

        anchors.fill: parent

    BandDrop {
        id: orPop
        panelId: "openrouter"
        anchorItem: orSlot
        barBottom: root.bandHeight
        panelWidth: 470
        OpenRouterPanel { widget: orWidget }
    }

    BandDrop {
        id: ocPop
        panelId: "opencode"
        anchorItem: ocSlot
        barBottom: root.bandHeight
        panelWidth: 470
        OpenCodePanel { widget: ocWidget }
    }

    BandDrop {
        id: sysPop
        panelId: "system"
        anchorItem: sysSlot
        barBottom: root.bandHeight
        panelWidth: 420
        SystemPanel { stats: root.stats }
    }

    BandDrop {
        id: clockPop
        panelId: "clock"
        anchorItem: clockSlot
        barBottom: root.bandHeight
        panelWidth: 360
        ClockPanel {}
    }

    BandDrop {
        id: mediaPop
        panelId: "media"
        anchorItem: mediaSlot
        barBottom: root.bandHeight
        panelWidth: 340
        MediaPanel {}
    }

    BandDrop {
        id: netPop
        panelId: "network"
        anchorItem: netSlot
        barBottom: root.bandHeight
        panelWidth: 420
        NetworkPanel { stats: root.stats }
    }

    BandDrop {
        id: powerPop
        panelId: "power"
        anchorItem: powerSlot
        barBottom: root.bandHeight
        panelWidth: 400
        PowerPanel { widget: powerWidget }
    }

    BandDrop {
        id: caffPop
        panelId: "caffeine"
        anchorItem: caffeineSlot
        barBottom: root.bandHeight
        panelWidth: 360
        CaffeinePanel { widget: caffeineWidget }
    }

    BandDrop {
        id: wsPop
        panelId: "workspaces"
        anchorItem: wsSlot
        barBottom: root.bandHeight
        panelWidth: 470
        WorkspacePanel {}
    }

    BandDrop {
        id: btPop
        panelId: "bluetooth"
        anchorItem: btSlot
        barBottom: root.bandHeight
        panelWidth: 300
        BluetoothPanel { widget: btWidget }
    }

    BandDrop {
        id: quickPop
        panelId: "quick"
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

    BandDrop {
        id: trayPop
        panelId: "tray"
        anchorItem: traySlot
        barBottom: root.bandHeight
        panelWidth: 320
        TrayPanel {}
    }
    }

    WallpaperPanel {
        id: wallpaperPanel
        targetScreen: root.screen
    }
}
