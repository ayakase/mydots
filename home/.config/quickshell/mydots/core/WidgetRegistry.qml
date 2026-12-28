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
            placeholder: root.u("../layouts/bars/bar/placeholders/SpecsPlaceholder.qml"),
            label: "System specs",
            icon: "󰍛",
            widget: root.u("../layouts/bars/bar/widgets/SpecsGroup.qml"),
            panel: root.u("../layouts/bars/bar/panels/SystemPanel.qml"),
            panelWidth: 420,
            panelStats: true,
            spacing: 10,
            click: "panel"
        },
        network: {
            placeholder: root.u("../layouts/bars/bar/placeholders/NetworkPlaceholder.qml"),
            label: "Network",
            icon: "󰖩",
            widget: root.u("../layouts/bars/bar/widgets/Network.qml"),
            panel: root.u("../layouts/bars/bar/panels/NetworkPanel.qml"),
            panelWidth: 420,
            panelStats: true,
            bindStats: true,
            click: "panel"
        },
        opencode: {
            placeholder: root.u("../layouts/bars/bar/placeholders/OpenCodePlaceholder.qml"),
            label: "OpenCode",
            icon: "󰚩",
            widget: root.u("../layouts/bars/bar/widgets/OpenCode.qml"),
            panel: root.u("../layouts/bars/bar/panels/OpenCodePanel.qml"),
            panelWidth: 470,
            panelWidget: true,
            click: "panel"
        },
        openrouter: {
            placeholder: root.u("../layouts/bars/bar/placeholders/OpenRouterPlaceholder.qml"),
            label: "OpenRouter",
            icon: "󰚩",
            widget: root.u("../layouts/bars/bar/widgets/OpenRouter.qml"),
            panel: root.u("../layouts/bars/bar/panels/OpenRouterPanel.qml"),
            panelWidth: 430,
            panelWidget: true,
            click: "panel"
        },
        workspaces: {
            placeholder: root.u("../layouts/bars/bar/placeholders/WorkspacesPlaceholder.qml"),
            label: "Workspaces",
            icon: "▦",
            widget: root.u("../layouts/bars/bar/widgets/WorkspacePills.qml"),
            panel: root.u("../layouts/bars/bar/panels/WorkspacePanel.qml"),
            panelWidth: 470,
            spacing: 5,
            click: "panel"
        },
        power: {
            placeholder: root.u("../layouts/bars/bar/placeholders/PowerPlaceholder.qml"),
            label: "Power mode",
            icon: "󰓅",
            widget: root.u("../layouts/bars/bar/widgets/PowerProfiles.qml"),
            panel: root.u("../layouts/bars/bar/panels/PowerPanel.qml"),
            panelWidth: 400,
            panelWidget: true,
            click: "power"
        },
        caffeine: {
            placeholder: root.u("../layouts/bars/bar/placeholders/CaffeinePlaceholder.qml"),
            label: "Caffeine",
            icon: "󰾪",
            widget: root.u("../layouts/bars/bar/widgets/Caffeine.qml"),
            panel: root.u("../layouts/bars/bar/panels/CaffeinePanel.qml"),
            panelWidth: 360,
            panelWidget: true,
            click: "caffeine"
        },
        media: {
            placeholder: root.u("../layouts/bars/bar/placeholders/MediaPlaceholder.qml"),
            label: "Media",
            icon: "♪",
            widget: root.u("../layouts/bars/bar/widgets/MediaGroup.qml"),
            panel: root.u("../layouts/bars/bar/panels/MediaPanel.qml"),
            panelWidth: 340,
            click: "media",
            wheel: "media"
        },
        notifications: {
            placeholder: root.u("../layouts/bars/bar/placeholders/NotificationsPlaceholder.qml"),
            label: "Notifications",
            icon: "󰂚",
            widget: root.u("../layouts/bars/bar/widgets/NotifBell.qml"),
            click: "notifications"
        },
        clock: {
            placeholder: root.u("../layouts/bars/bar/placeholders/ClockPlaceholder.qml"),
            label: "Clock",
            icon: "󰥔",
            widget: root.u("../layouts/bars/bar/widgets/ClockPill.qml"),
            panel: root.u("../layouts/bars/bar/panels/ClockPanel.qml"),
            panelWidth: 360,
            spacing: 6,
            click: "panel"
        },
        bluetooth: {
            placeholder: root.u("../layouts/bars/bar/placeholders/BluetoothPlaceholder.qml"),
            label: "Bluetooth",
            icon: "󰂯",
            widget: root.u("../layouts/bars/bar/widgets/Bluetooth.qml"),
            panel: root.u("../layouts/bars/bar/panels/BluetoothPanel.qml"),
            panelWidth: 300,
            panelWidget: true,
            click: "bluetooth"
        },
        quick: {
            placeholder: root.u("../layouts/bars/bar/placeholders/QuickPlaceholder.qml"),
            label: "Quick settings",
            icon: "󰒓",
            widget: root.u("../layouts/bars/bar/widgets/QuickGroup.qml"),
            panel: root.u("../layouts/bars/bar/panels/QuickPanel.qml"),
            panelWidth: 380,
            spacing: 8,
            click: "panel"
        },
        ports: {
            placeholder: root.u("../layouts/bars/bar/placeholders/PortsPlaceholder.qml"),
            label: "Ports",
            icon: "󰒍",
            widget: root.u("../layouts/bars/bar/widgets/Ports.qml"),
            panel: root.u("../layouts/bars/bar/panels/PortsPanel.qml"),
            panelWidth: 440,
            panelWidget: true,
            click: "panel"
        },
        privacy: {
            placeholder: root.u("../layouts/bars/bar/placeholders/PrivacyPlaceholder.qml"),
            label: "Privacy",
            icon: "󰍬",
            widget: root.u("../layouts/bars/bar/widgets/Privacy.qml"),
            visibleWhen: "active",
            highlighted: false,
            click: "none"
        },
        tray: {
            placeholder: root.u("../layouts/bars/bar/placeholders/TrayPlaceholder.qml"),
            label: "Tray",
            icon: "▣",
            widget: root.u("../layouts/bars/bar/widgets/Tray.qml"),
            panel: root.u("../layouts/bars/bar/panels/TrayPanel.qml"),
            panelWidth: 320,
            visibleWhen: "hasWidth",
            highlighted: false,
            click: "panel"
        },
        updates: {
            placeholder: root.u("../layouts/bars/bar/placeholders/UpdatesPlaceholder.qml"),
            label: "Updates",
            icon: "󰚰",
            widget: root.u("../layouts/bars/bar/widgets/Updates.qml"),
            click: "updates"
        },
        keybind: {
            placeholder: root.u("../layouts/bars/bar/placeholders/KeybindPlaceholder.qml"),
            label: "Keybinds",
            icon: "󰌌",
            widget: root.u("../layouts/bars/bar/widgets/KeybindHint.qml"),
            click: "none"
        },
        separator: {
            placeholder: root.u("../layouts/bars/bar/placeholders/SeparatorPlaceholder.qml"),
            label: "Separator",
            icon: "│",
            special: "separator"
        },
        spacer: {
            placeholder: root.u("../layouts/bars/bar/placeholders/SpacerPlaceholder.qml"),
            label: "Spacer",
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

    // Every module MUST declare a placeholder component: the bar editor loads
    // it to render a side-effect-free preview that matches the real widget.
    // Entries without a placeholder are treated as invalid (not loadable).
    function hasPlaceholder(type) {
        const e = root.entries[String(type || "")]
        return !!(e && typeof e.placeholder === "string" && e.placeholder.length > 0)
    }

    function isValidType(type) {
        return root.hasPlaceholder(type)
    }

    function palette() {
        const out = []
        for (let i = 0; i < root.order.length; ++i) {
            const type = root.order[i]
            const e = root.entries[type]
            if (e && root.hasPlaceholder(type))
                out.push({ type: type, label: e.label, icon: e.icon || "" })
        }
        return out
    }
}
