// RailSpace.qml — reserves screen space for the Caelestia-style frame:
// left bar width plus right/bottom border thickness. One unit per screen.
import QtQuick
import Quickshell
import Quickshell.Wayland

Item {
    id: root

    required property var modelData

    component Zone: PanelWindow {
        required property var scr
        required property bool atLeft
        required property bool atRight
        required property bool atBottom
        required property real size

        screen: scr
        anchors.left: atLeft
        anchors.right: atRight
        anchors.bottom: atBottom
        implicitWidth: 1
        implicitHeight: 1
        exclusiveZone: size
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-frame-space"
    }

    Zone {
        scr: root.modelData
        atLeft: true
        atRight: false
        atBottom: false
        size: ShellLayout.railWidth
    }
    Zone {
        scr: root.modelData
        atLeft: false
        atRight: true
        atBottom: false
        size: ShellLayout.railBorder
    }
    Zone {
        scr: root.modelData
        atLeft: false
        atRight: false
        atBottom: true
        size: ShellLayout.railBorder
    }
}
