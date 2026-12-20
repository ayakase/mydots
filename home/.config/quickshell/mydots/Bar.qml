// Bar.qml — the bar, built from Quickshell islands.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "."
import "panels"
import "widgets"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: 4
    margins.left: 8
    margins.right: 8
    implicitHeight: 38
    color: "transparent"

    property var stats: ({})
    property real vol: 0
    property bool volMuted: false
    property real micLevel: 0
    property bool micMuted: false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── số liệu hệ thống (cpu/mem/temps/fan/backlight/network) ──────
    Process {
        id: statsProc
        command: ["python3", Qt.resolvedUrl("scripts/qs-stats.py").toString().replace("file://", "")]
        stdout: SplitParser {
            onRead: (line) => {
                try {
                    root.stats = JSON.parse(line)
                } catch (e) {
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: {
            if (!statsProc.running) statsProc.running = true
        }
    }

    Component.onCompleted: statsProc.running = true

    // ── âm lượng loa ────────────────────────────────────────────────
    Process {
        id: volProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/Volume:\s*([0-9.]+)(\s*\[MUTED\])?/)
                if (m) {
                    root.vol = parseFloat(m[1])
                    root.volMuted = !!m[2]
                }
            }
        }
    }

    // ── âm lượng micro ──────────────────────────────────────────────
    Process {
        id: micProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/Volume:\s*([0-9.]+)(\s*\[MUTED\])?/)
                if (m) {
                    root.micLevel = parseFloat(m[1])
                    root.micMuted = !!m[2]
                }
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!volProc.running) volProc.running = true
            if (!micProc.running) micProc.running = true
        }
    }

    IpcHandler {
        target: "panels"
        function toggle(id: string) { Panels.toggle(id) }
        function close() { Panels.close() }
        function state(): string {
            return Panels.active
        }
    }

    IpcHandler {
        target: "openrouter"
        function toggle() {
            orPop.toggle()
        }
        function state(): string {
            return JSON.stringify({
                pill: orWidget.pillText,
                islandW: orIsland.width,
                islandH: orIsland.height,
                widgetW: orWidget.width,
                widgetH: orWidget.height,
                opacity: orIsland.opacity,
                open: orPop.open,
                visible: orPop.visible
            })
        }
    }


    RowLayout {
        anchors.fill: parent
        spacing: 8

        // ── trái: pin · cpu · ram · nhiệt · quạt ────────────────────
        Island {
            id: sysIsland
            Layout.fillHeight: true
            spacing: 10
            Battery {}
            Cpu { stats: root.stats }
            Memory { stats: root.stats }
            Temps { stats: root.stats }
            Fan { stats: root.stats }
            onClicked: sysPop.toggle()
        }

        // ── trái: power profile ─────────────────────────────────────
        Island {
            id: powerIsland
            Layout.fillHeight: true
            PowerProfiles { id: powerWidget }
        }

        // ── trái: caffeine ──────────────────────────────────────────
        Island {
            id: caffeineIsland
            Layout.fillHeight: true
            Caffeine { id: caffeineWidget }
        }

        // ── trái: đồng hồ ───────────────────────────────────────────
        Island {
            id: clockIsland
            Layout.fillHeight: true
            spacing: 10
            onClicked: clockPop.toggle()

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

        // ── trái: media + cava ──────────────────────────────────────
        Island {
            id: mediaIsland
            Layout.fillHeight: true
            spacing: 8
            onClicked: mediaPop.toggle()
            onWheeled: (delta) => mediaWidget.seek(delta > 0 ? 1 : -1)

            Media { id: mediaWidget }
            Cava { id: cavaWidget }
        }

        Item { Layout.fillWidth: true }

        // ── giữa: workspaces ────────────────────────────────────────
        Island {
            id: wsIsland
            Layout.fillHeight: true
            WorkspacePills {}
        }

        Item { Layout.fillWidth: true }

        // ── phải: openrouter (bấm để viên thuốc phình thành panel) ─
        Island {
            id: orIsland
            Layout.fillHeight: true
            // no outline: this pill melts into the panel, so the edge must not
            // change when the morph block takes over
            border.color: "transparent"
            onClicked: orPop.toggle()
            OpenRouter {
                id: orWidget
                Layout.fillHeight: true
                onActivated: orPop.toggle()
            }
        }

        // ── phải: bluetooth ─────────────────────────────────────────
        Island {
            id: btIsland
            Layout.fillHeight: true
            Bluetooth { id: btWidget }
        }

        // ── phải: sáng màn · âm lượng · micro · update · keybind ────
        Island {
            id: quickIsland
            Layout.fillHeight: true
            spacing: 10
            Backlight { stats: root.stats }
            Volume {
                level: root.vol
                muted: root.volMuted
            }
            Mic {
                level: root.micLevel
                muted: root.micMuted
            }
            Updates { id: updatesWidget }
            KeybindHint {}
        }

        // ── phải: mạng ──────────────────────────────────────────────
        Island {
            id: netIsland
            Layout.fillHeight: true
            Network { stats: root.stats }
            onClicked: netPop.toggle()
        }

        // ── phải: privacy (chỉ hiện khi có app ghi màn hình/micro) ──
        Island {
            Layout.fillHeight: true
            visible: privacy.active
            Privacy { id: privacy }
        }

        // ── phải: tray ──────────────────────────────────────────────
        Island {
            id: trayIsland
            Layout.fillHeight: true
            visible: trayWidget.implicitWidth > 0
            Tray { id: trayWidget }
        }
    }

    // ── panels: one morph component, one open panel at a time ───────
    MorphPanel {
        id: orPop
        panelId: "openrouter"
        targetScreen: root.screen
        anchorItem: orIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        compactText: orWidget.pillText
        compactColor: orWidget.available ? Theme.fg : Theme.muted
        panelWidth: 470

        OpenRouterPanel {
            widget: orWidget
        }
    }

    MorphPanel {
        id: sysPop
        panelId: "system"
        targetScreen: root.screen
        anchorItem: sysIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 420
        tabText: false
        tabSpacing: 10

        tabContent: [
            Battery {},
            Cpu { stats: root.stats },
            Memory { stats: root.stats },
            Temps { stats: root.stats },
            Fan { stats: root.stats }
        ]

        SystemPanel {
            stats: root.stats
        }
    }

    MorphPanel {
        id: clockPop
        panelId: "clock"
        targetScreen: root.screen
        anchorItem: clockIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 360
        tabText: false
        tabSpacing: 10

        tabContent: [
            Text {
                text: Qt.formatDateTime(clock.date, "hh:mm")
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
                font.bold: true
            },
            Text {
                text: Qt.formatDateTime(clock.date, "ddd dd/MM")
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
            }
        ]

        ClockPanel {}
    }

    MorphPanel {
        id: mediaPop
        panelId: "media"
        targetScreen: root.screen
        anchorItem: mediaIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 340
        tabText: false
        tabSpacing: 8

        tabContent: [
            Media {},
            Text {
                text: cavaWidget.bars
                color: Theme.accent
                opacity: 0.9
                font.family: Theme.font
                font.pixelSize: 12
            }
        ]

        onTabWheeled: (delta) => mediaWidget.seek(delta > 0 ? 1 : -1)
        onTabClicked: mediaWidget.toggle()

        MediaPanel {}
    }

    MorphPanel {
        id: netPop
        panelId: "network"
        targetScreen: root.screen
        anchorItem: netIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 420
        tabText: false
        tabSpacing: 5

        tabContent: [
            Network { stats: root.stats }
        ]

        NetworkPanel {
            stats: root.stats
        }
    }

    MorphPanel {
        id: powerPop
        panelId: "power"
        targetScreen: root.screen
        anchorItem: powerIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 330
        tabText: false
        tabSpacing: 6

        tabContent: [
            Text {
                text: "󰾅"
                color: powerWidget.current === "power-saver" ? Theme.accent : Theme.muted
                opacity: powerWidget.current === "power-saver" ? 1 : 0.55
                font.family: Theme.font
                font.pixelSize: 12
            },
            Text {
                text: "󰾆"
                color: powerWidget.current === "balanced" ? Theme.accent : Theme.muted
                opacity: powerWidget.current === "balanced" ? 1 : 0.55
                font.family: Theme.font
                font.pixelSize: 12
            },
            Text {
                text: "󰓅"
                color: powerWidget.current === "performance" ? Theme.accent : Theme.muted
                opacity: powerWidget.current === "performance" ? 1 : 0.55
                font.family: Theme.font
                font.pixelSize: 12
            }
        ]

        onTabClicked: powerWidget.cycle()

        PowerPanel {
            widget: powerWidget
        }
    }

    MorphPanel {
        id: caffPop
        panelId: "caffeine"
        targetScreen: root.screen
        anchorItem: caffeineIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 300
        tabText: false
        tabSpacing: 8

        tabContent: [
            Text {
                text: caffeineWidget.label
                color: caffeineWidget.enabled ? "#98c379" : Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
            }
        ]

        onTabClicked: caffeineWidget.toggle()

        CaffeinePanel {
            widget: caffeineWidget
        }
    }

    MorphPanel {
        id: wsPop
        panelId: "workspaces"
        targetScreen: root.screen
        anchorItem: wsIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 470
        tabText: false
        tabSpacing: 0

        tabContent: [
            WorkspacePills {}
        ]

        WorkspacePanel {}
    }

    MorphPanel {
        id: btPop
        panelId: "bluetooth"
        targetScreen: root.screen
        anchorItem: btIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 300
        tabText: false
        tabSpacing: 6

        tabContent: [
            Text {
                text: btWidget.label
                color: btWidget.state.startsWith("disabled")
                    || btWidget.state.startsWith("disconnected") ? Theme.muted : Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
            }
        ]

        onTabClicked: btWidget.openManager()

        BluetoothPanel {
            widget: btWidget
        }
    }

    MorphPanel {
        id: quickPop
        panelId: "quick"
        targetScreen: root.screen
        anchorItem: quickIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 380
        tabText: false
        tabSpacing: 10

        // mirrored with plain texts bound to the same values: no second set of
        // polling widgets, so the width matches the bar pill exactly
        tabContent: [
            RowLayout {
                spacing: 3
                Text {
                    text: ["󰃞", "󰃟", "󰃟", "󰃠", "󰃠", "󰃠", "󰃠", "󰃠", "󰃠"][
                        Math.max(0, Math.min(8, Math.round(
                            (root.stats.backlight !== undefined && root.stats.backlight !== null
                                ? root.stats.backlight : 0) / 12.5)))]
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 12
                }
                Text {
                    text: (root.stats.backlight !== undefined && root.stats.backlight !== null
                        ? root.stats.backlight : 0) + "%"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            },
            RowLayout {
                spacing: 3
                Text {
                    text: root.volMuted ? "󰝟" : (root.vol >= 0.5 ? "󰕾" : "󰖀")
                    color: root.volMuted ? Theme.muted : Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 12
                }
                Text {
                    text: Math.round(root.vol * 100) + "%"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            },
            Text {
                text: root.micMuted ? "󰍭" : "󰍬"
                color: root.micMuted ? Theme.muted : Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
            },
            Text {
                text: updatesWidget.label
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 12
            },
            Text {
                text: "󰌌"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 12
            }
        ]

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

    MorphPanel {
        id: trayPop
        panelId: "tray"
        targetScreen: root.screen
        anchorItem: trayIsland
        anchorOriginX: root.margins.left
        anchorOriginY: root.margins.top
        panelWidth: 320
        tabText: false
        tabSpacing: 6

        tabContent: [
            Tray {}
        ]

        TrayPanel {}
    }

}
