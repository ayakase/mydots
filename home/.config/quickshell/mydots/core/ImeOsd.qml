// ImeOsd.qml — fcitx5 input-method HUD, shown while Super+Space is held.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    property string imName: ""
    property string title: "Input method"
    property string code: ""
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

    function setIm(name) {
        root.imName = name || ""
        if (root.imName === "bamboo") {
            root.title = "Bamboo (Telex)"
            root.code = "VI"
        } else if (root.imName === "keyboard-us") {
            root.title = "English (US)"
            root.code = "EN"
        } else if (root.imName === "mozc") {
            root.title = "Mozc"
            root.code = "JA"
        } else {
            root.title = root.imName !== "" ? root.imName : "Input method"
            root.code = ""
        }
    }

    function show(name) {
        if (Date.now() - root.lastHiddenAt < 120) return
        root.setIm(name)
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
                title: root.title,
                code: root.code
            })
        }
    }

    PanelWindow {
        id: win

        visible: life.shown
        screen: root.targetScreen
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: 140
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-ime"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            id: card

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 70 - (1 - life.progress) * 10
            width: content.implicitWidth + 40
            height: 44
            radius: 14
            color: Theme.bg
            border.width: 1
            border.color: Theme.line
            opacity: life.progress
            scale: 0.96 + 0.04 * life.progress
            transformOrigin: Item.Bottom

            RowLayout {
                id: content
                anchors.centerIn: parent
                spacing: 10

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: root.imName !== "keyboard-us" && root.imName !== ""
                        ? Theme.accent : Theme.dim
                }

                Text {
                    text: root.title
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.bold: true
                }

                Text {
                    visible: root.code !== ""
                    text: root.code
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }
    }
}
