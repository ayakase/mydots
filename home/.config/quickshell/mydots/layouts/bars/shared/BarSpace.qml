// BarSpace.qml — invisible layer-shell surface that reserves the top
// ShellLayout.barInset px for the bar. The bar itself is a full-screen overlay
// (so its SDF blob can host dropdowns), which means it cannot reserve space by
// itself; this 1×1 transparent window with an explicit exclusiveZone tells
// Hyprland where tiled windows should start below the bar.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../../core"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors.top: true
    implicitWidth: 1
    implicitHeight: 1
    exclusiveZone: ShellLayout.barInset
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-morph"
}
