// ImeOsd.qml — fcitx5 mode carousel made of separate square cards:
// active mode card in the middle, the other two dimmed on either side.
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
    readonly property int currentIndex: {
        const i = root.methods.indexOf(root.imName)
        return i < 0 ? 0 : i
    }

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

    function sourceFor(id) {
        if (id === "bamboo")
            return "file:///usr/share/icons/hicolor/scalable/apps/org.fcitx.Fcitx5.fcitx_bamboo.svg"
        if (id === "mozc")
            return "file:///usr/share/icons/hicolor/128x128/apps/org.fcitx.Fcitx5.fcitx_mozc.png"
        return "file://" + Quickshell.env("HOME")
            + "/.local/share/icons/Tela-circle-dracula/scalable/devices/input-keyboard.svg"
    }

    function show(name) {
        if (Date.now() - root.lastHiddenAt < 150) return
        root.imName = name || "keyboard-us"
        life.show()
    }

    function hide() {
        root.lastHiddenAt = Date.now()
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

        Item {
            id: stage

            anchors.centerIn: parent
            width: 280
            height: 140
            opacity: life.progress
            scale: 0.94 + 0.06 * life.progress

            Repeater {
                model: root.methods

                delegate: Item {
                    id: slot

                    required property string modelData
                    required property int index

                    readonly property int offset: (slot.index - root.currentIndex + root.methods.length) % root.methods.length
                    readonly property bool current: slot.offset === 0
                    readonly property real targetSize: slot.current ? 108 : 60
                    readonly property real targetX: slot.current
                        ? (stage.width - slot.targetSize) / 2
                        : (slot.offset === 1 ? stage.width - 12 - slot.targetSize : 12)
                    readonly property real targetY: (stage.height - slot.targetSize) / 2

                    x: slot.targetX
                    y: slot.targetY
                    width: slot.targetSize
                    height: slot.targetSize
                    z: slot.current ? 2 : 1

                    Behavior on x {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on y {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on width {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        id: tile

                        anchors.fill: parent
                        radius: slot.current ? 28 : 18
                        color: Theme.bg
                        border.width: 1
                        border.color: slot.current ? Theme.accent : Theme.line
                        opacity: slot.current ? 1.0 : 0.62

                        Behavior on radius {
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: slot.current ? 72 : 40
                            height: width
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            sourceSize.width: 128
                            sourceSize.height: 128
                            source: root.sourceFor(slot.modelData)
                            opacity: slot.current ? 1.0 : 0.75

                            Behavior on width {
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }
                            Behavior on opacity {
                                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }
            }
        }
    }
}
