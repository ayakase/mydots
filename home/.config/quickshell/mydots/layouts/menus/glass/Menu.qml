// layouts/menus/glass/Menu.qml — glass clipboard history / keybind sheet card.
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
    property bool open: false
    property bool previewOn: false
    property bool closing: false
    property bool overlayIn: false
    property bool panelIn: false
    property string title: ""
    property string query: ""
    property int selected: 0
    property var all: []
    property var items: []

    readonly property int rowH: root.mode === "keys" ? 32 : 38
    readonly property int rowGap: 2
    readonly property int maxRows: root.mode === "keys" ? 11 : 9
    readonly property int shownRows: Math.min(root.items.length, root.maxRows)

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
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        inp.text = ""
        root.all = []
        root.items = []
        reader.command = m === "keys"
            ? ["sh", "-c", "cat \"$HOME/.config/quickshell/mydots/data/keybinds.txt\""]
            : ["cliphist", "list"]
        reader.running = true
        if (!root.previewOn) inp.forceActiveFocus()
        panelTimer.restart()
    }

    function dismiss() {
        if (!root.open && !root.closing) return
        // closing must be true before open flips false, otherwise the
        // visible binding evaluates false for one frame and the layer
        // surface is unmapped + remapped -> flash/flicker
        root.closing = true
        root.previewOn = false
        root.open = false
        root.panelIn = false
        overlayOutTimer.restart()
        closeTimer.restart()
        root.query = ""
    }

    Timer {
        id: panelTimer
        interval: 120
        onTriggered: if (root.open) root.panelIn = true
    }

    Timer {
        id: overlayOutTimer
        interval: 100
        onTriggered: if (!root.open) root.overlayIn = false
    }

    Timer {
        id: closeTimer
        interval: 260
        onTriggered: root.closing = false
    }

    function activate(i) {
        if (root.previewOn) return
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

    IpcHandler {
        target: "clipboard"
        function open() { root.openWith("clipboard") }
        function close() { root.dismiss() }
    }

    IpcHandler {
        target: "keys"
        function open() { root.openWith("keys") }
        function close() { root.dismiss() }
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

    PanelWindow {
        id: win

        visible: root.open || root.closing
        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: (root.previewOn || root.closing) ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-menu"
        WlrLayershell.keyboardFocus: root.open && !root.previewOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // fullscreen dim: fades in first, never scales with the card
        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: root.overlayIn ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: panel

            width: 660
            // exact height: card chrome + the visible row block, so a row is
            // never clipped in half at the bottom edge
            height: body.implicitHeight + 36
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.16
            radius: 26
            clip: true
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.cardTop, 0.85)

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(Theme.cardTop.r, Theme.cardTop.g, Theme.cardTop.b, 1) }
                GradientStop { position: 0.6; color: Theme.mix(Theme.cardTop, Theme.accent, 0.12) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1) }
            }

            opacity: root.panelIn ? 1 : 0
            scale: root.panelIn ? 1 : 0.94

            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 190 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.panelIn ? 220 : 130; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
            }

            // glossy top sheen (rounded to the card silhouette)
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: parent.radius - 1
                opacity: 0.75
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.90) }
                    GradientStop { position: Math.min(1.0, 90 / Math.max(1, panel.height - 2)); color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                }
            }

            ColumnLayout {
                id: body

                anchors.fill: parent
                anchors.margins: 18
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
                    Layout.preferredHeight: root.shownRows > 0
                        ? root.shownRows * (root.rowH + root.rowGap) - root.rowGap : 0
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
                        height: root.rowH
                        radius: 12
                        color: row.current
                            ? Theme.alpha(Theme.accent, 0.22)
                            : (rowHover.hovered ? Theme.alpha(Theme.accent, 0.10) : "transparent")
                        border.width: row.current ? 1 : 0
                        border.color: Theme.accentSoft

                        Behavior on color { ColorAnimation { duration: 120 } }

                        HoverHandler {
                            id: rowHover
                            onHoveredChanged: {
                                if (hovered) root.selected = row.index
                            }
                        }

                        Rectangle {
                            visible: row.current
                            x: 6
                            y: 8
                            width: 3
                            height: row.height - 16
                            radius: 1.5
                            color: Theme.accent
                        }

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
            if (Preview.active && Preview.kind === "menu")
                root.openWith("clipboard", true)
            else if (root.previewOn)
                root.dismiss()
        }
    }

    Component.onCompleted: {
        if (Preview.active && Preview.kind === "menu")
            root.openWith("clipboard", true)
    }

}
