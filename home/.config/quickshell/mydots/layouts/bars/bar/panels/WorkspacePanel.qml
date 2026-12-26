import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Io
import "../../../../core"
import "."

// WorkspacePanel.qml — a live mini-map of every workspace: windows are drawn
// where they actually are, not as a list.
Item {
    id: root

    property var clients: ({})
    property var monitors: ({})
    property string pendingFocus: ""

    readonly property var spaces: Hyprland.workspaces.values

    function reload() {
        if (!listProc.running) listProc.running = true
        if (!monProc.running) monProc.running = true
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

    function monitorFor(client) {
        return root.monitors[String(client.mon)] || { x: 0, y: 0, w: 1920, h: 1200 }
    }

    function chipColour(name, alpha) {
        let h = 0
        for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 360
        return Qt.hsla(h / 360, 0.6, 0.62, alpha === undefined ? 0.55 : alpha)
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
                        map[id].push({
                            cls: c.class || "",
                            title: c.title || "",
                            x: c.at[0], y: c.at[1],
                            w: c.size[0], h: c.size[1],
                            mon: c.monitor
                        })
                    }
                    root.clients = map
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: monProc
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(this.text)
                    const map = {}
                    for (const m of list) {
                        const sc = m.scale && m.scale > 0 ? m.scale : 1
                        map[String(m.id)] = {
                            x: m.x, y: m.y,
                            w: m.width / sc, h: m.height / sc
                        }
                    }
                    root.monitors = map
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
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰍜"
            title: "Workspaces"
            sub: "live window layout, click to jump"
            meta: root.spaces.length + " open"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Flow {
            width: parent.width
            spacing: 10

            Repeater {
                model: root.spaces

                Rectangle {
                    id: wsCard
                    required property var modelData

                    readonly property var apps: root.appsFor(modelData.id)
                    readonly property real cardW: (body.width - 10) / 2

                    width: cardW
                    height: 158
                    radius: 10
                    color: modelData.focused ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                         : (cardHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.07) : Theme.chip)
                    border.width: modelData.focused ? 1 : 0
                    border.color: Theme.accentSoft

                    HoverHandler {
                        id: cardHover
                    }

                    Column {
                        x: 8
                        y: 7
                        width: parent.width - 16
                        spacing: 5

                        Row {
                            spacing: 6

                            Rectangle {
                                width: 20
                                height: 20
                                radius: 6
                                color: modelData.focused ? Theme.accent : Theme.chip

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.id
                                    color: modelData.focused ? Theme.on : Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: wsCard.apps.length + (wsCard.apps.length === 1 ? " window" : " windows")
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
                        }

                        // the actual layout
                        Rectangle {
                            width: parent.width
                            height: 104
                            radius: 6
                            color: Qt.rgba(0, 0, 0, 0.28)
                            border.width: 1
                            border.color: Theme.line
                            clip: true

                            Repeater {
                                model: wsCard.apps

                                Rectangle {
                                    required property var modelData

                                    readonly property var mon: root.monitorFor(modelData)
                                    readonly property real sc: Math.min(parent.width / mon.w,
                                                                       parent.height / mon.h)
                                    readonly property real ox: (parent.width - mon.w * sc) / 2
                                    readonly property real oy: (parent.height - mon.h * sc) / 2

                                    x: ox + (modelData.x - mon.x) * sc
                                    y: oy + (modelData.y - mon.y) * sc
                                    width: Math.max(6, modelData.w * sc)
                                    height: Math.max(6, modelData.h * sc)
                                    radius: 2
                                    color: root.chipColour(root.appName(modelData.cls), 0.55)
                                    border.width: 1
                                    border.color: root.chipColour(root.appName(modelData.cls), 0.9)

                                    Text {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        text: parent.width > 40 ? root.appName(modelData.cls) : ""
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 8
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: wsCard.apps.length === 0
                                text: "empty"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 10
                            }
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
}
