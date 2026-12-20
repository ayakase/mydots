// Launcher.qml — app and window finder.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    property string mode: "apps"      // apps | windows
    property bool open: false
    property string query: ""
    property int selected: 0
    property var entries: []

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function refresh() {
        const q = root.query.trim().toLowerCase()

        if (root.mode === "windows") {
            let list = Hyprland.toplevels.values.filter(t => t.title && t.title.length > 0)
            if (q) list = list.filter(t => t.title.toLowerCase().includes(q))
            root.entries = list
        } else {
            let list = DesktopEntries.applications.values.filter(e => !e.noDisplay)
            if (q) {
                list = list.filter(e => ((e.name || "") + " " + (e.genericName || "") + " " +
                                         (e.comment || "")).toLowerCase().includes(q))
            }
            list = list.slice().sort((a, b) => (a.name || "").localeCompare(b.name || ""))
            root.entries = list
        }

        root.selected = 0
    }

    function openWith(m) {
        root.mode = m
        root.query = ""
        root.open = true
        input.text = ""
        root.refresh()
        input.forceActiveFocus()
    }

    function dismiss() {
        root.open = false
        root.query = ""
    }

    Timer {
        interval: 300
        repeat: true
        running: root.open && root.mode === "apps" && root.entries.length === 0
        onTriggered: root.refresh()
    }

    function moveSel(delta) {
        if (root.entries.length === 0) return
        root.selected = Math.max(0, Math.min(root.entries.length - 1, root.selected + delta))
        list.positionViewAtIndex(root.selected, ListView.Contain)
    }

    function activate(i) {
        const e = root.entries[i]
        if (!e) return
        root.dismiss()
        if (root.mode === "windows") {
            Hyprland.dispatch("focuswindow address:" + e.address)
        } else {
            e.execute()
        }
    }

    IpcHandler {
        target: "launcher"
        function apps() { root.openWith("apps") }
        function windows() { root.openWith("windows") }
        function toggle() { root.open ? root.dismiss() : root.openWith("apps") }
        function dismiss() { root.dismiss() }
        function state(): string {
            return JSON.stringify({ open: root.open, mode: root.mode, selected: root.selected,
                                    count: root.entries.length })
        }
    }

    PanelWindow {
        id: win

        visible: root.open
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
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // no visible backdrop; an invisible catcher still closes on outside click
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        Rectangle {
            id: panel

            width: 640
            height: Math.min(480, 128 + Math.max(0, list.contentHeight))
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.16
            radius: 20
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            MouseArea {
                anchors.fill: parent
            }

            Shortcut {
                sequence: "Up"
                onActivated: root.moveSel(-1)
            }
            Shortcut {
                sequence: "Down"
                onActivated: root.moveSel(1)
            }
            Shortcut {
                sequence: "Escape"
                onActivated: root.dismiss()
            }
            Shortcut {
                sequence: "Return"
                onActivated: root.activate(root.selected)
            }
            Shortcut {
                sequence: "Enter"
                onActivated: root.activate(root.selected)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: root.mode === "windows" ? "󰖯" : "󰍉"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 17
                    }

                    TextInput {
                        id: input

                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 16
                        selectionColor: Theme.accentSoft
                        selectedTextColor: Theme.on
                        clip: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text.length === 0
                            text: root.mode === "windows" ? "Find a window…" : "Find an app…"
                            color: Theme.dim
                            font: input.font
                        }

                        onTextChanged: {
                            root.query = text
                            root.refresh()
                        }
                    }

                    Rectangle {
                        radius: 8
                        height: 24
                        width: countText.implicitWidth + 16
                        color: Theme.chip

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: root.entries.length + (root.mode === "windows" ? " wins" : " apps")
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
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
                    spacing: 3
                    model: root.entries
                    currentIndex: root.selected
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: row

                        required property int index
                        required property var modelData

                        readonly property bool current: row.index === root.selected

                        width: list.width
                        height: 44
                        radius: 10
                        color: row.current ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.12)
                             : (rowHover.hovered ? Theme.chip : "transparent")

                        HoverHandler {
                            id: rowHover
                            onHoveredChanged: {
                                if (hovered) root.selected = row.index
                            }
                        }

                        Rectangle {
                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 22
                            radius: 2
                            color: Theme.accent
                            opacity: row.current ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation { duration: 120 }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Item {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectFit
                                    source: root.mode === "windows"
                                        ? "" : (row.modelData.icon
                                            ? Quickshell.iconPath(row.modelData.icon) : "")
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: root.mode === "windows"
                                    text: "󰖯"
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: root.mode === "windows" ? row.modelData.title : row.modelData.name
                                    color: row.current ? Theme.fg : Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                    font.bold: row.current
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: root.mode === "windows" ? ""
                                        : (row.modelData.genericName || row.modelData.comment || "")
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    visible: text !== ""
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activate(row.index)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.line
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "↑ ↓  select    ↵  open    esc  close"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.mode === "windows" ? "window switcher" : "application finder"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
