// ImeOsd.qml — fcitx5 mode carousel: active icon in the middle, the other
// two dimmed on either side; switching slides the next one into the center.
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

            Rectangle {
                anchors.centerIn: parent
                width: 90
                height: 90
                radius: 45
                color: Theme.alpha(Theme.accent, 0.10)
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.45)
            }

            Repeater {
                model: root.methods

                delegate: Item {
                    id: slot

                    required property string modelData
                    required property int index

                    readonly property int offset: (slot.index - root.currentIndex + root.methods.length) % root.methods.length
                    readonly property bool current: slot.offset === 0
                    readonly property real targetSize: slot.current ? 66 : 38
                    readonly property real targetX: slot.current
                        ? (card.width - slot.targetSize) / 2
                        : (slot.offset === 1 ? card.width - 10 - slot.targetSize : 10)
                    readonly property real targetY: (card.height - slot.targetSize) / 2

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

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        sourceSize.width: 128
                        sourceSize.height: 128
                        source: root.sourceFor(slot.modelData)
                        opacity: slot.current ? 1.0 : 0.32

                        Behavior on opacity {
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }
}
