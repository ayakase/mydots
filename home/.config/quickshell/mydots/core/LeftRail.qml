// LeftRail.qml — persistent vertical bar on the left edge. It stays visible
// as the anchor for every side panel; panels open to its right.
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "."

PanelWindow {
    id: root

    property string active: ""
    signal triggered(string id)

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    screen: root.targetScreen
    anchors {
        top: true
        bottom: true
        left: true
    }
    margins.top: ShellLayout.windowTop
    margins.bottom: ShellLayout.railInset
    margins.left: ShellLayout.railInset
    implicitWidth: ShellLayout.railWidth
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-left-rail"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: railBg

        anchors.fill: parent
        radius: 20
        color: Theme.alpha(Theme.mix(Theme.bg, Theme.cardTop, 0.35), 0.88)
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.10)
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: 0.5
            shadowBlur: 0.7
            shadowVerticalOffset: 6
            shadowHorizontalOffset: 2
            blurMax: 28
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 9
        anchors.bottomMargin: 9
        spacing: 6

        RailButton {
            icon: "󰒓"
            id: "settings"
            label: "Shell settings"
        }
        RailButton {
            icon: "󰂚"
            id: "notifications"
            label: "Notifications"
        }
        RailButton {
            icon: "󰇮"
            id: "mail"
            label: "Mail"
        }
        RailButton {
            icon: "󰅍"
            id: "clipboard"
            label: "Clipboard"
        }
        RailButton {
            icon: "󰌌"
            id: "keys"
            label: "Keybinds"
        }
        RailButton {
            icon: "󰆿"
            id: "cursor"
            label: "Cursor"
        }

        Item { Layout.fillHeight: true }

        RailButton {
            icon: "󰐥"
            id: "power"
            label: "Power"
        }
    }

    component RailButton: Rectangle {
        id: btn

        required property string icon
        required property string id
        required property string label

        readonly property bool on: root.active === btn.id

        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 36
        implicitHeight: 36
        radius: 12
        color: btn.on ? Theme.alpha(Theme.accent, 0.22)
            : (hover.hovered ? Theme.alpha(Theme.fg, 0.08) : "transparent")
        border.width: btn.on ? 1 : 0
        border.color: Theme.alpha(Theme.accent, 0.45)
        scale: hover.hovered ? 1.08 : 1

        Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
        Behavior on scale {
            NumberAnimation { duration: Motion.dur(Motion.fast); easing.type: Motion.enter }
        }

        Text {
            anchors.centerIn: parent
            text: btn.icon
            color: btn.on ? Theme.accent
                : (hover.hovered ? Theme.fg : Theme.muted)
            font.family: Theme.font
            font.pixelSize: 18
        }

        HoverHandler { id: hover }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.triggered(btn.id)
        }
    }
}
