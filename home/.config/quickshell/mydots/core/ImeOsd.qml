// ImeOsd.qml — fcitx5 mode picker: three input-method icons, active one lit,
// centered while Super+Space is held.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    property string imName: "keyboard-us"
    property double lastHiddenAt: 0

    readonly property var methods: ["keyboard-us", "bamboo", "mozc"]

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

    function sourceFor(id) {
        if (id === "bamboo")
            return "file:///usr/share/icons/hicolor/scalable/apps/org.fcitx.Fcitx5.fcitx_bamboo.svg"
        if (id === "mozc")
            return "file:///usr/share/icons/hicolor/128x128/apps/org.fcitx.Fcitx5.fcitx_mozc.png"
        return "file://" + Quickshell.env("HOME")
            + "/.local/share/icons/Tela-circle-dracula/scalable/devices/input-keyboard.svg"
    }

    function show(name) {
        if (Date.now() - root.lastHiddenAt < 120) return
        root.imName = name || "keyboard-us"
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
                im: root.imName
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
            width: 188
            height: 188
            radius: 34
            color: Theme.bg
            border.width: 1
            border.color: Theme.line
            opacity: life.progress
            scale: 0.92 + 0.08 * life.progress

            Row {
                anchors.centerIn: parent
                spacing: 9

                Repeater {
                    model: root.methods

                    delegate: Rectangle {
                        id: slot

                        required property string modelData
                        readonly property bool current: root.imName === slot.modelData

                        width: 50
                        height: 50
                        radius: 14
                        color: slot.current
                            ? Theme.alpha(Theme.accent, 0.16) : "transparent"
                        border.width: slot.current ? 1 : 0
                        border.color: slot.current ? Theme.accent : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: Motion.fast }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 40
                            height: 40
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            sourceSize.width: 128
                            sourceSize.height: 128
                            source: root.sourceFor(slot.modelData)
                            opacity: slot.current ? 1.0 : 0.34
                            scale: slot.current ? 1.0 : 0.86

                            Behavior on opacity {
                                NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
                            }
                            Behavior on scale {
                                NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }
            }
        }
    }
}
