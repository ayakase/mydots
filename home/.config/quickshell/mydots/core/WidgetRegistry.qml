// WidgetRegistry.qml — metadata for every item type that can live in the bar.
// The bar renderer, BarConfig validation and the bar editor all read this one
// table, so adding a new bar widget means adding one entry here.
pragma Singleton
import QtQuick

QtObject {
    id: root

    function u(path) { return Qt.resolvedUrl(path).toString() }

    readonly property var entries: ({
        specs: {
            label: "System specs",
            short: "Specs",
            icon: "󰍛",
            widget: root.u("../layouts/bars/bar/widgets/SpecsGroup.qml"),
            panel: root.u("../layouts/bars/bar/panels/SystemPanel.qml"),
            panelWidth: 420,
            panelStats: true,
            spacing: 10,
            click: "panel"
        },
        network: {
            label: "Network",
            short: "Net",
            icon: "󰖩",
            widget: root.u("../layouts/bars/bar/widgets/Network.qml"),
            panel: root.u("../layouts/bars/bar/panels/NetworkPanel.qml"),
            panelWidth: 420,
            panelStats: true,
            bindStats: true,
            click: "panel"
        },
        opencode: {
            label: "OpenCode",
            short: "OpenCode",
            icon: "󰚩",
            widget: root.u("../layouts/bars/bar/widgets/OpenCode.qml"),
            panel: root.u("../layouts/bars/bar/panels/OpenCodePanel.qml"),
            panelWidth: 470,
            panelWidget: true,
            click: "panel"
        },
        openrouter: {
            label: "OpenRouter",
            short: "Router",
            icon: "󰚩",
            widget: root.u("../layouts/bars/bar/widgets/OpenRouter.qml"),
            panel: root.u("../layouts/bars/bar/panels/OpenRouterPanel.qml"),
            panelWidth: 430,
            panelWidget: true,
            click: "panel"
        },
        workspaces: {
            label: "Workspaces",
            short: "Spaces",
            icon: "▦",
            widget: root.u("../layouts/bars/bar/widgets/WorkspacePills.qml"),
            panel: root.u("../layouts/bars/bar/panels/WorkspacePanel.qml"),
            panelWidth: 470,
            spacing: 5,
            click: "panel"
        },
        power: {
            label: "Power mode",
            short: "Power",
            icon: "󰓅",
            widget: root.u("../layouts/bars/bar/widgets/PowerProfiles.qml"),
            panel: root.u("../layouts/bars/bar/panels/PowerPanel.qml"),
            panelWidth: 400,
            panelWidget: true,
            click: "power"
        },
        caffeine: {
            label: "Caffeine",
            short: "Caff",
            icon: "󰾪",
            widget: root.u("../layouts/bars/bar/widgets/Caffeine.qml"),
            panel: root.u("../layouts/bars/bar/panels/CaffeinePanel.qml"),
            panelWidth: 360,
            panelWidget: true,
            click: "caffeine"
        },
        media: {
            label: "Media",
            short: "Media",
            icon: "♪",
            widget: root.u("../layouts/bars/bar/widgets/MediaGroup.qml"),
            panel: root.u("../layouts/bars/bar/panels/MediaPanel.qml"),
            panelWidth: 340,
            click: "media",
            wheel: "media"
        },
        notifications: {
            label: "Notifications",
            short: "Notif",
            icon: "󰂚",
            widget: root.u("../layouts/bars/bar/widgets/NotifBell.qml"),
            click: "notifications"
        },
        clock: {
            label: "Clock",
            short: "Clock",
            icon: "󰥔",
            widget: root.u("../layouts/bars/bar/widgets/ClockPill.qml"),
            panel: root.u("../layouts/bars/bar/panels/ClockPanel.qml"),
            panelWidth: 360,
            spacing: 6,
            click: "panel"
        },
        bluetooth: {
            label: "Bluetooth",
            short: "BT",
            icon: "󰂯",
            widget: root.u("../layouts/bars/bar/widgets/Bluetooth.qml"),
            panel: root.u("../layouts/bars/bar/panels/BluetoothPanel.qml"),
            panelWidth: 300,
            panelWidget: true,
            click: "bluetooth"
        },
        quick: {
            label: "Quick settings",
            short: "Quick",
            icon: "󰒓",
            widget: root.u("../layouts/bars/bar/widgets/QuickGroup.qml"),
            panel: root.u("../layouts/bars/bar/panels/QuickPanel.qml"),
            panelWidth: 380,
            spacing: 8,
            click: "panel"
        },
        ports: {
            label: "Ports",
            short: "Ports",
            icon: "󰒍",
            widget: root.u("../layouts/bars/bar/widgets/Ports.qml"),
            panel: root.u("../layouts/bars/bar/panels/PortsPanel.qml"),
            panelWidth: 440,
            panelWidget: true,
            click: "panel"
        },
        privacy: {
            label: "Privacy",
            short: "Priv",
            icon: "󰍬",
            widget: root.u("../layouts/bars/bar/widgets/Privacy.qml"),
            visibleWhen: "active",
            highlighted: false,
            click: "none"
        },
        tray: {
            label: "Tray",
            short: "Tray",
            icon: "▣",
            widget: root.u("../layouts/bars/bar/widgets/Tray.qml"),
            panel: root.u("../layouts/bars/bar/panels/TrayPanel.qml"),
            panelWidth: 320,
            visibleWhen: "hasWidth",
            highlighted: false,
            click: "panel"
        },
        updates: {
            label: "Updates",
            short: "Upd",
            icon: "󰚰",
            widget: root.u("../layouts/bars/bar/widgets/Updates.qml"),
            click: "updates"
        },
        keybind: {
            label: "Keybinds",
            short: "Keys",
            icon: "󰌌",
            widget: root.u("../layouts/bars/bar/widgets/KeybindHint.qml"),
            click: "none"
        },
        separator: {
            label: "Separator",
            short: "Sep",
            icon: "│",
            special: "separator"
        },
        spacer: {
            label: "Spacer",
            short: "Gap",
            icon: "↔",
            special: "spacer"
        }
    })

    readonly property var order: [
        "specs", "network", "opencode", "openrouter", "workspaces", "clock",
        "media", "power", "caffeine", "bluetooth", "quick", "ports",
        "notifications", "privacy", "tray", "updates", "keybind",
        "separator", "spacer"
    ]

    function entry(type) {
        return root.entries[String(type || "")] || null
    }

    function isValidType(type) {
        return !!root.entries[String(type || "")]
    }

    function palette() {
        const out = []
        for (let i = 0; i < root.order.length; ++i) {
            const type = root.order[i]
            const e = root.entries[type]
            if (e) out.push({ type: type, label: e.label, icon: e.icon || "" })
        }
        return out
    }
}
