import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Io
import ".."
import "."

// WorkspacePanel.qml — workspaces and the windows sitting on each one.
Item {
    id: root

    property var clients: ({})
    property string pendingFocus: ""

    readonly property var spaces: Hyprland.workspaces.values

    function reload() {
        if (!listProc.running) listProc.running = true
    }

    function focusWorkspace(id) {
        root.pendingFocus = String(id)
        focusProc.command = ["hyprctl", "dispatch",
            "hl.dsp.focus({ workspace = " + id + " })"]
        focusProc.running = true
        Panels.close()
    }

    function appsFor(id) {
        return root.clients[String(id)] || []
    }

    function chipColour(name) {
        let h = 0
        for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 360
        return Qt.hsla(h / 360, 0.55, 0.62, 0.18)
    }

    function appName(cls) {
        if (!cls) return "?"
        return cls.split(".")[0].replace(/-stable$/, "").replace(/-bin$/, "")
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Process {
        id: listProc
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(this.text)
                    const map = {}
                    for (const c of list) {
                        if (!c.mapped) continue
                        const id = String(c.workspace ? c.workspace.id : 0)
                        if (!map[id]) map[id] = []
                        map[id].push({ cls: c.class || "", title: c.title || "" })
                    }
                    root.clients = map
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: focusProc
        command: []
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reload()
    }

    Column {
        id: body
        width: parent.width
        spacing: 8

        PanelHeader {
            width: parent.width
            icon: "󰍜"
            title: "Workspaces"
            sub: "click a workspace to jump to it"
            meta: root.spaces.length + " open"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Repeater {
            model: root.spaces

            Rectangle {
                id: wsRow
                required property var modelData

                width: body.width
                height: rowBody.implicitHeight + 14
                radius: 10
                color: rowHover.hovered ? Qt.rgba(1, 1, 1, 0.04)
                     : (modelData.focused ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.08)
                                          : "transparent")

                HoverHandler {
                    id: rowHover
                }

                RowLayout {
                    id: rowBody
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 10

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 8
                        color: modelData.focused ? Theme.accent : Theme.chip

                        Text {
                            anchors.centerIn: parent
                            text: modelData.id
                            color: modelData.focused ? Theme.on : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: root.appsFor(modelData.id)

                            Rectangle {
                                required property var modelData

                                height: 22
                                width: chipText.implicitWidth + 14
                                radius: 7
                                color: root.chipColour(root.appName(modelData.cls))

                                Text {
                                    id: chipText
                                    anchors.centerIn: parent
                                    text: root.appName(modelData.cls)
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.focusWorkspace(wsRow.modelData.id)
                                }
                            }
                        }

                        Text {
                            visible: root.appsFor(modelData.id).length === 0
                            text: "empty"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 10
                            height: 22
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    Text {
                        text: root.appsFor(modelData.id).length
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusWorkspace(modelData.id)
                }
            }
        }
    }
}
