// WidgetRegistry.qml — metadata for the reusable bar widgets and their
// dropdown panels. Code-defined bar layouts mount them with BarWidget; adding
// a new widget means adding one entry here and a widget QML module.
pragma Singleton
import QtQuick

QtObject {
    id: root

    function u(path) { return Qt.resolvedUrl(path).toString() }

    readonly property var entries: ({
        battery: {
            label: "Battery",
            icon: "󰁹",
            widget: root.u("../layouts/bars/shared/widgets/Battery.qml"),
            click: "none"
        },
        cpu: {
            label: "CPU",
            icon: "󰍛",
            widget: root.u("../layouts/bars/shared/widgets/Cpu.qml"),
            bindStats: true,
            click: "none"
        },
        memory: {
            label: "Memory",
            icon: "󰾆",
            widget: root.u("../layouts/bars/shared/widgets/Memory.qml"),
            bindStats: true,
            click: "none"
        },
        temps: {
            label: "Temperatures",
            icon: "󰔏",
            widget: root.u("../layouts/bars/shared/widgets/Temps.qml"),
            bindStats: true,
            click: "none"
        },
        fan: {
            label: "Fan",
            icon: "󰈐",
            widget: root.u("../layouts/bars/shared/widgets/Fan.qml"),
            bindStats: true,
            click: "none"
        },
        backlight: {
            label: "Backlight",
            icon: "󰃟",
            widget: root.u("../layouts/bars/shared/widgets/Backlight.qml"),
            bindStats: true,
            click: "none"
        },
        volume: {
            label: "Volume",
            icon: "󰕾",
            widget: root.u("../layouts/bars/shared/widgets/Volume.qml"),
            click: "none"
        },
        mic: {
            label: "Microphone",
            icon: "󰍬",
            widget: root.u("../layouts/bars/shared/widgets/Mic.qml"),
            click: "none"
        },
        track: {
            label: "Now playing",
            icon: "♪",
            widget: root.u("../layouts/bars/shared/widgets/Media.qml"),
            click: "media",
            wheel: "media"
        },
        cava: {
            label: "Cava",
            icon: "▁▂▃",
            widget: root.u("../layouts/bars/shared/widgets/Cava.qml"),
            click: "none"
        },
        specs: {
            label: "System specs",
            icon: "󰍛",
            widget: root.u("../layouts/bars/shared/widgets/SpecsGroup.qml"),
            panel: root.u("../layouts/bars/shared/panels/SystemPanel.qml"),
            panelWidth: 420,
            panelStats: true,
            spacing: 10,
            click: "panel"
        },
        network: {
            label: "Network",
            icon: "󰖩",
            widget: root.u("../layouts/bars/shared/widgets/Network.qml"),
            panel: root.u("../layouts/bars/shared/panels/NetworkPanel.qml"),
            panelWidth: 420,
            panelStats: true,
            bindStats: true,
            click: "panel"
        },
        opencode: {
            label: "OpenCode",
            icon: "󰚩",
            widget: root.u("../layouts/bars/shared/widgets/OpenCode.qml"),
            panel: root.u("../layouts/bars/shared/panels/OpenCodePanel.qml"),
            panelWidth: 470,
            panelWidget: true,
            click: "panel"
        },
        openrouter: {
            label: "OpenRouter",
            icon: "󰚩",
            widget: root.u("../layouts/bars/shared/widgets/OpenRouter.qml"),
            panel: root.u("../layouts/bars/shared/panels/OpenRouterPanel.qml"),
            panelWidth: 430,
            panelWidget: true,
            click: "panel"
        },
        workspaces: {
            label: "Workspaces",
            icon: "▦",
            widget: root.u("../layouts/bars/shared/widgets/WorkspacePills.qml"),
            panel: root.u("../layouts/bars/shared/panels/WorkspacePanel.qml"),
            panelWidth: 470,
            spacing: 5,
            click: "panel"
        },
        power: {
            label: "Power mode",
            icon: "󰓅",
            widget: root.u("../layouts/bars/shared/widgets/PowerProfiles.qml"),
            panel: root.u("../layouts/bars/shared/panels/PowerPanel.qml"),
            panelWidth: 400,
            panelWidget: true,
            click: "power"
        },
        caffeine: {
            label: "Caffeine",
            icon: "󰾪",
            widget: root.u("../layouts/bars/shared/widgets/Caffeine.qml"),
            panel: root.u("../layouts/bars/shared/panels/CaffeinePanel.qml"),
            panelWidth: 360,
            panelWidget: true,
            click: "caffeine"
        },
        media: {
            label: "Media",
            icon: "♪",
            widget: root.u("../layouts/bars/shared/widgets/MediaGroup.qml"),
            panel: root.u("../layouts/bars/shared/panels/MediaPanel.qml"),
            panelWidth: 340,
            click: "media",
            wheel: "media"
        },
        notifications: {
            label: "Notifications",
            icon: "󰂚",
            widget: root.u("../layouts/bars/shared/widgets/NotifBell.qml"),
            click: "notifications"
        },
        mail: {
            label: "Mail",
            icon: "󰇮",
            widget: root.u("../layouts/bars/shared/widgets/Mail.qml"),
            click: "mail"
        },
        clock: {
            label: "Clock",
            icon: "󰥔",
            widget: root.u("../layouts/bars/shared/widgets/ClockPill.qml"),
            panel: root.u("../layouts/bars/shared/panels/ClockPanel.qml"),
            panelWidth: 360,
            spacing: 6,
            click: "panel"
        },
        bluetooth: {
            label: "Bluetooth",
            icon: "󰂯",
            widget: root.u("../layouts/bars/shared/widgets/Bluetooth.qml"),
            panel: root.u("../layouts/bars/shared/panels/BluetoothPanel.qml"),
            panelWidth: 300,
            panelWidget: true,
            click: "bluetooth"
        },
        quick: {
            label: "Quick settings",
            icon: "󰒓",
            widget: root.u("../layouts/bars/shared/widgets/QuickGroup.qml"),
            panel: root.u("../layouts/bars/shared/panels/QuickPanel.qml"),
            panelWidth: 380,
            spacing: 8,
            click: "panel"
        },
        ports: {
            label: "Ports",
            icon: "󰒍",
            widget: root.u("../layouts/bars/shared/widgets/Ports.qml"),
            panel: root.u("../layouts/bars/shared/panels/PortsPanel.qml"),
            panelWidth: 440,
            panelWidget: true,
            click: "panel"
        },
        privacy: {
            label: "Privacy",
            icon: "󰍬",
            widget: root.u("../layouts/bars/shared/widgets/Privacy.qml"),
            visibleWhen: "active",
            highlighted: false,
            click: "none"
        },
        tray: {
            label: "Tray",
            icon: "▣",
            widget: root.u("../layouts/bars/shared/widgets/Tray.qml"),
            panel: root.u("../layouts/bars/shared/panels/TrayPanel.qml"),
            panelWidth: 320,
            visibleWhen: "hasWidth",
            highlighted: false,
            click: "panel"
        },
        updates: {
            label: "Updates",
            icon: "󰚰",
            widget: root.u("../layouts/bars/shared/widgets/Updates.qml"),
            click: "updates"
        },
        keybind: {
            label: "Keybinds",
            icon: "󰌌",
            widget: root.u("../layouts/bars/shared/widgets/KeybindHint.qml"),
            click: "none"
        }
    })

    function entry(type) {
        return root.entries[String(type || "")] || null
    }
}
