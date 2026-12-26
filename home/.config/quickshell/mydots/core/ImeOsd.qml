// ImeOsd.qml — centered fcitx5 logo while Super+Space is held.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    property string imName: ""
    property string iconName: "input-keyboard"
    property string iconSource: "file://" + Quickshell.env("HOME")
        + "/.local/share/icons/Tela-circle-dracula/scalable/devices/input-keyboard.svg"
    property double lastHiddenAt: 0

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    SurfaceState {
        id: life
        openDuration: Motion.fast
        closeDuration: Motion.fast
        openEasing: Motion.enter
        closeEasing: Motion.exit
    }

    Timer {
        id: safety
        interval: 2500
        onTriggered: life.hide()
    }

    function iconPathFor(name) {
        if (name === "bamboo")
            return "file:///usr/share/icons/hicolor/scalable/apps/org.fcitx.Fcitx5.fcitx_bamboo.svg"
        if (name === "mozc")
            return "file:///usr/share/icons/hicolor/128x128/apps/org.fcitx.Fcitx5.fcitx_mozc.png"
        return "file://" + Quickshell.env("HOME")
            + "/.local/share/icons/Tela-circle-dracula/scalable/devices/input-keyboard.svg"
    }

    function show(name) {
        if (Date.now() - root.lastHiddenAt < 120) return
        root.imName = name || ""
        if (root.imName === "bamboo") root.iconName = "fcitx_bamboo"
        else if (root.imName === "mozc") root.iconName = "fcitx_mozc"
        else root.iconName = "input-keyboard"
        root.iconSource = root.iconPathFor(root.imName)
        life.show()
        safety.restart()
    }

    function hide() {
        root.lastHiddenAt = Date.now()
        safety.stop()
        life.hide()
    }

    IpcHandler {
        target: "ime"
        function display(name: string) { root.show(name) }
        function hide() { root.hide() }
        function state(): string {
            return JSON.stringify({
                visible: life.shown,
                open: life.open,
                progress: Number(life.progress.toFixed(4)),
                im: root.imName,
                icon: root.iconName
            })
        }
    }

    PanelWindow {
        id: win

        visible: life.shown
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
        WlrLayershell.namespace: "quickshell-ime"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        Rectangle {
            id: card

            anchors.centerIn: parent
            width: 132
            height: 132
            radius: 26
            color: Theme.bg
            border.width: 1
            border.color: Theme.line
            opacity: life.progress
            scale: 0.92 + 0.08 * life.progress

            Image {
                anchors.centerIn: parent
                width: 104
                height: 104
                fillMode: Image.PreserveAspectFit
                smooth: true
                sourceSize.width: 256
                sourceSize.height: 256
                source: root.iconSource
            }
        }
    }
}
