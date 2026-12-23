// Menu.qml — hai picker dùng chung một khung: clipboard history + keybind sheet.
// Clipboard history and keybind sheet.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."
import "../../../core"

Scope {
    id: root

    property string mode: "clipboard"   // clipboard | keys
    property bool hosted: true
    property bool previewOn: false

    readonly property alias open: life.open
    readonly property alias shown: life.shown
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress

    signal surfaceIdle()
    property string title: ""
    property string query: ""
    property int selected: 0
    property var all: []
    property var items: []

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function parseKeys(text) {
        const out = []
        for (const raw of text.split("\n")) {
            const line = raw.replace(/\s+$/, "")
            if (line.trim().length === 0) continue
            const m = line.match(/^(.+?)\s{2,}(.*)$/)
            if (m) out.push({ id: "", key: m[1].trim(), label: m[2].trim() })
            else out.push({ id: "", key: "", label: line.trim() })
        }
        return out
    }

    function parseClips(text) {
        const out = []
        for (const raw of text.split("\n")) {
            if (!raw) continue
            const tab = raw.indexOf("\t")
            const id = tab >= 0 ? raw.slice(0, tab) : ""
            const label = tab >= 0 ? raw.slice(tab + 1) : raw
            out.push({ id: id, key: "", label: label })
        }
        return out
    }

    function refresh() {
        const q = root.query.trim().toLowerCase()
        root.items = q ? root.all.filter(it => it.label.toLowerCase().includes(q)) : root.all
        root.selected = 0
    }

    function openWith(m, preview) {
        root.previewOn = !!preview
        root.mode = m
        root.title = m === "keys" ? "Phím tắt" : "Clipboard"
        root.query = ""
        inp.text = ""
        root.all = []
        root.items = []
        reader.command = m === "keys"
            ? ["sh", "-c", "cat \"$HOME/.config/quickshell/mydots/data/keybinds.txt\""]
            : ["cliphist", "list"]
        reader.running = true
        life.show()
        if (!root.previewOn) inp.forceActiveFocus()
    }

    function dismiss() {
        if (!life.open && !life.shown) return
        root.previewOn = false
        life.hide()
    }

    function activate(i) {
        if (root.previewOn || !life.open) return
        const it = root.items[i]
        if (!it) {
            root.dismiss()
            return
        }
        if (root.mode === "clipboard" && it.id !== "") {
            copy.command = ["sh", "-c", "cliphist decode " + it.id + " | wl-copy"]
            copy.running = true
        }
        root.dismiss()
    }



    Process {
        id: reader
        command: []

        stdout: StdioCollector {
            onStreamFinished: {
                root.all = root.mode === "keys" ? root.parseKeys(this.text) : root.parseClips(this.text)
                root.refresh()
            }
        }
    }

    Process {
        id: copy
        command: []
    }

    SurfaceState {
        id: life
        openDuration: Motion.card
        closeDuration: Motion.fast
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: root.surfaceClosed()
    }

    onHostedChanged: {
        if (!root.hosted) root.dismiss()
        else if (Preview.active && Preview.kind === "menu")
            root.openWith("clipboard", true)
        else if (life.shown)
            root.openWith(root.mode, false)
    }

    function surfaceClosed() {
        root.previewOn = false
        root.query = ""
        inp.text = ""
        root.surfaceIdle()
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
        WlrLayershell.layer: (root.previewOn || life.closing) ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: life.open && !root.previewOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // fullscreen dim: fades in first, never scales with the card
        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: life.progress

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: panel

            width: 640
            height: Math.min(460, 96 + list.contentHeight)
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.18
            radius: 18
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            opacity: life.progress
            scale: 0.96 + 0.04 * life.progress

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: root.mode === "keys" ? "󰌌" : "󰅇"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    TextInput {
                        id: inp

                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 15
                        selectionColor: Theme.accentSoft
                        selectedTextColor: Theme.on
                        clip: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: inp.text.length === 0
                            text: root.title
                            color: Theme.muted
                            font: inp.font
                        }

                        onTextChanged: {
                            root.query = text
                            root.refresh()
                        }

                        Keys.onPressed: (event) => {
                            if (event.key === Qt.Key_Escape) {
                                root.dismiss()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Down) {
                                root.selected = Math.min(root.selected + 1, Math.max(0, root.items.length - 1))
                                list.positionViewAtIndex(root.selected, ListView.Contain)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Up) {
                                root.selected = Math.max(root.selected - 1, 0)
                                list.positionViewAtIndex(root.selected, ListView.Contain)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.activate(root.selected)
                                event.accepted = true
                            }
                        }
                    }

                    Text {
                        text: root.items.length
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                ListView {
                    id: list

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: root.items
                    currentIndex: root.selected
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: row

                        required property int index
                        required property var modelData

                        readonly property bool current: row.index === root.selected

                        width: list.width
                        height: root.mode === "keys" ? 30 : 34
                        radius: 8
                        color: row.current ? Theme.chip : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 14

                            Text {
                                visible: root.mode === "keys"
                                Layout.preferredWidth: 250
                                text: row.modelData.key
                                color: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.label
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: root.mode === "keys" ? 12 : 13
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            onEntered: root.selected = row.index
                            onClicked: root.activate(row.index)
                        }
                    }
                }
            }
        }
    }
    Connections {
        target: Preview
        function onChanged() {
            if (!root.hosted) return
            if (Preview.active && Preview.kind === "menu")
                root.openWith("clipboard", true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

    Component.onCompleted: {
        if (root.hosted && Preview.active && Preview.kind === "menu")
            root.openWith("clipboard", true)
    }

}
