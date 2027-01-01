// LeftRail.qml — Caelestia-style persistent frame: a full-height left bar
// seamlessly merged with a thin right/bottom border and rounded inner corners.
// It stays visible as the anchor for every side panel.
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "."

PanelWindow {
    id: root

    property string active: ""
    signal triggered(string id, real centerY)
    signal hovered(string id, real centerY)

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }
    readonly property bool frameOn: ShellLayout.barSurface

    screen: root.targetScreen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-left-rail"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Only the rail strip accepts pointer input; frame borders pass clicks.
    mask: Region {
        x: 0
        y: ShellLayout.barInset
        width: ShellLayout.railWidth
        height: root.height - ShellLayout.barInset
    }

    // ── frame geometry ──────────────────────────────────────────────────
    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: ShellLayout.railWidth
        color: Theme.bg
    }

    Rectangle {
        visible: root.frameOn
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: ShellLayout.railBorder
        color: Theme.bg
    }

    Rectangle {
        visible: root.frameOn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: ShellLayout.railBorder
        color: Theme.bg
    }

    // Rounded inner corners where the bar meets the bar/top and borders.
    Item {
        visible: root.frameOn
        anchors.fill: parent

        Corner {
            x: ShellLayout.railWidth
            y: ShellLayout.barInset
        }
        Corner {
            x: root.width - ShellLayout.railBorder - ShellLayout.railCorner
            y: ShellLayout.barInset
            rotation: 90
        }
        Corner {
            x: root.width - ShellLayout.railBorder - ShellLayout.railCorner
            y: root.height - ShellLayout.railBorder - ShellLayout.railCorner
            rotation: 180
        }
        Corner {
            x: ShellLayout.railWidth
            y: root.height - ShellLayout.railBorder - ShellLayout.railCorner
            rotation: 270
        }
    }

    component Corner: Shape {
        implicitWidth: ShellLayout.railCorner
        implicitHeight: ShellLayout.railCorner
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Theme.bg

            PathLine {
                x: ShellLayout.railCorner
                y: 0
            }
            PathArc {
                x: 0
                y: ShellLayout.railCorner
                radiusX: ShellLayout.railCorner
                radiusY: ShellLayout.railCorner
                direction: PathArc.Counterclockwise
            }
        }
    }

    // ── top-left logo ───────────────────────────────────────────────────
    Image {
        source: "../assets/cachyos-logo.png"
        x: Math.round((ShellLayout.railWidth - 22) / 2)
        y: 9
        width: 22
        height: 22
        fillMode: Image.PreserveAspectFit
        sourceSize.width: 64
        sourceSize.height: 64
        asynchronous: false
    }

    function centerFor(id) {
        const item = buttonColumn.children.find(c => c && c.id === id)
        return item && typeof item.centerY === "function" ? item.centerY() : 0
    }

    // ── rail buttons ────────────────────────────────────────────────────
    ColumnLayout {
        id: buttonColumn
        anchors.left: parent.left
        width: ShellLayout.railWidth
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: ShellLayout.barInset + 126
        anchors.bottomMargin: ShellLayout.railBorder + 12
        spacing: 6

        RailButton { icon: "󰒓"; id: "settings" }
        RailButton { icon: "󰃠"; id: "controls" }
        RailButton { icon: "󰂚"; id: "notifications" }
        RailButton { icon: "󰇮"; id: "mail" }
        RailButton { icon: "󰅍"; id: "clipboard" }
        RailButton { icon: "󰌌"; id: "keys" }
        RailButton { icon: "󰆿"; id: "cursor" }

        Item { Layout.fillHeight: true }

        RailButton { icon: "󰐥"; id: "power" }
    }

    component RailButton: Rectangle {
        id: btn

        required property string icon
        required property string id

        readonly property bool on: root.active === btn.id

        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 34
        implicitHeight: 34
        radius: 11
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
            font.pixelSize: 16
        }

        function centerY() {
            return btn.mapToItem(null, btn.width / 2, btn.height / 2).y
        }

        HoverHandler {
            id: hover
            onHoveredChanged: if (hovered) root.hovered(btn.id, btn.centerY())
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.triggered(btn.id, btn.centerY())
        }
    }
}
