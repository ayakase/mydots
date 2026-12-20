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

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.45)

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: panel

            width: 620
            height: Math.min(440, 92 + list.contentHeight)
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.18
            radius: 18
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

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
                        text: root.mode === "windows" ? "󰖯" : "󰍉"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    TextInput {
                        id: input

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
                            visible: input.text.length === 0
                            text: root.mode === "windows" ? "Tìm cửa sổ…" : "Tìm ứng dụng…"
                            color: Theme.muted
                            font: input.font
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
                                root.selected = Math.min(root.selected + 1, Math.max(0, root.entries.length - 1))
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
                        text: root.entries.length + (root.mode === "windows" ? " win" : " app")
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
                    model: root.entries
                    currentIndex: root.selected
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: row

                        required property int index
                        required property var modelData

                        readonly property bool current: row.index === root.selected

                        width: list.width
                        height: 38
                        radius: 10
                        color: row.current ? Theme.chip : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Image {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                fillMode: Image.PreserveAspectFit
                                source: {
                                    if (root.mode === "windows") return ""
                                    return row.modelData.icon ? Quickshell.iconPath(row.modelData.icon) : ""
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.mode === "windows" ? row.modelData.title : row.modelData.name
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                elide: Text.ElideRight
                            }

                            Text {
                                text: root.mode === "windows" ? "" : (row.modelData.comment || "")
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.maximumWidth: 200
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
}
