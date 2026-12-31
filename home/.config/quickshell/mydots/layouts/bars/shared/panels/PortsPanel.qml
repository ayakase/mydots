import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../../../core"
import "."

// PortsPanel.qml — listening TCP/UDP sockets, owning process and a kill
// action (SIGTERM, escalating to SIGKILL).
Item {
    id: root

    property var widget
    property string proto: "tcp"
    property var armed: ({})
    property string copiedKey: ""

    readonly property var allPorts: root.widget ? root.widget.ports : []
    readonly property var filtered: {
        const out = []
        for (let i = 0; i < root.allPorts.length; ++i) {
            const p = root.allPorts[i]
            if (p && p.proto === root.proto) out.push(p)
        }
        return out
    }

    // 6 rows of 46px + 5 gaps of 2px
    readonly property int maxListHeight: 286

    function rowKey(p) {
        return p.proto + ":" + p.port + ":"
            + (p.pid === null || p.pid === undefined ? "0" : String(p.pid))
            + ":" + (p.name || "")
    }

    function detail(p) {
        const bits = []
        if (p.pid !== null && p.pid !== undefined) bits.push("pid " + p.pid)
        if (p.addr) bits.push(p.addr)
        return bits.join(" · ")
    }

    function copyRow(p) {
        let host = (p.addrs && p.addrs.length > 0) ? p.addrs[0] : (p.addr || "")
        if (host.indexOf("%") >= 0) host = host.substring(0, host.indexOf("%"))
        if (host === "*" || host === "0.0.0.0" || host === "::") host = "localhost"
        if (host.indexOf(":") >= 0 && host.charAt(0) !== "[") host = "[" + host + "]"
        copyProc.command = ["wl-copy", host + ":" + p.port]
        copyProc.running = true
        root.copiedKey = root.rowKey(p)
        copiedTimer.restart()
    }

    function pressKill(p, key) {
        if (!root.widget || !p.pids || p.pids.length === 0) return
        if (!root.armed[key]) {
            const a = Object.assign({}, root.armed)
            a[key] = true
            root.armed = a
            armTimer.restart()
            return
        }
        const a = Object.assign({}, root.armed)
        delete a[key]
        root.armed = a
        root.widget.kill(p.pids)
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Process { id: copyProc; command: [] }

    Timer {
        id: armTimer
        interval: 3500
        onTriggered: root.armed = ({})
    }

    Timer {
        id: copiedTimer
        interval: 1400
        onTriggered: root.copiedKey = ""
    }

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰒍"
            title: "Ports"
            sub: root.widget && root.widget.ready
                ? root.widget.tcpCount + " tcp · " + root.widget.udpCount + " udp"
                : "scanning…"
            meta: root.widget && root.widget.updated !== ""
                ? "updated " + root.widget.updated : ""
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // proto filter + refresh --------------------------------------
        RowLayout {
            width: parent.width
            spacing: 6

            Row {
                spacing: 6

                Repeater {
                    model: [
                        { id: "tcp", label: "TCP", count: root.widget ? root.widget.tcpCount : 0 },
                        { id: "udp", label: "UDP", count: root.widget ? root.widget.udpCount : 0 }
                    ]

                    delegate: Rectangle {
                        id: chip

                        required property var modelData
                        readonly property bool active: root.proto === modelData.id

                        width: chipText.implicitWidth + 20
                        height: 26
                        radius: 13
                        color: active ? Theme.alpha(Theme.accent, 0.20)
                             : chipHover.hovered ? Theme.chip : "transparent"
                        border.width: 1
                        border.color: active ? Theme.accentSoft : Theme.line

                        HoverHandler {
                            id: chipHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: chip.modelData.label + "  " + chip.modelData.count
                            color: chip.active ? Theme.fg : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.bold: chip.active
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.proto = chip.modelData.id
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 26
                height: 26
                radius: 8
                color: refreshHover.hovered ? Theme.chip : "transparent"

                HoverHandler {
                    id: refreshHover
                    cursorShape: Qt.PointingHandCursor
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 12
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.widget) root.widget.refresh()
                }
            }
        }

        // socket list --------------------------------------------------
        Item {
            width: parent.width
            height: root.filtered.length === 0 ? 46
                : Math.min(listCol.implicitHeight, root.maxListHeight)

            Flickable {
                id: flick
                anchors.fill: parent
                visible: root.filtered.length > 0
                clip: true
                contentWidth: width
                contentHeight: listCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: listCol
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: root.filtered

                        delegate: Rectangle {
                            id: rowItem

                            required property var modelData
                            readonly property string key: root.rowKey(modelData)
                            readonly property bool isArmed: root.armed[key] === true
                            readonly property bool isCopied: root.copiedKey === key
                            readonly property bool killable: modelData.pid !== null
                                && modelData.pid !== undefined
                                && !(root.widget && root.widget.killing)

                            width: listCol.width
                            height: 46
                            radius: 9
                            color: rowHover.hovered ? Theme.chip : "transparent"

                            HoverHandler { id: rowHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyRow(rowItem.modelData)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 10

                                Text {
                                    Layout.preferredWidth: 52
                                    text: String(rowItem.modelData.port)
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: rowItem.modelData.name !== ""
                                            ? rowItem.modelData.name
                                            : "unknown (another user)"
                                        color: rowItem.modelData.name !== ""
                                            ? Theme.fg : Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        text: rowItem.isCopied
                                            ? "copied host:port"
                                            : root.detail(rowItem.modelData)
                                        color: rowItem.isCopied ? Theme.teal : Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    id: killBtn

                                    width: 56
                                    height: 26
                                    radius: 8
                                    enabled: rowItem.killable
                                    opacity: enabled ? 1 : 0.4
                                    color: rowItem.isArmed
                                        ? Theme.alpha(Theme.red, 0.22)
                                        : (killHover.hovered && killBtn.enabled
                                            ? Theme.chip : Theme.alpha(Theme.fg, 0.04))
                                    border.width: 1
                                    border.color: rowItem.isArmed
                                        ? Theme.alpha(Theme.red, 0.6) : Theme.line

                                    HoverHandler {
                                        id: killHover
                                        enabled: killBtn.enabled
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "kill"
                                        color: rowItem.isArmed
                                            ? Theme.red
                                            : (rowItem.killable ? Theme.muted : Theme.dim)
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: rowItem.isArmed
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: killBtn.enabled
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.pressKill(rowItem.modelData, rowItem.key)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: flick.visible && flick.contentHeight > flick.height
                x: flick.width - 3
                width: 3
                radius: 1.5
                height: Math.max(18, flick.height * flick.height / flick.contentHeight)
                y: (flick.height - height) * Math.max(0, Math.min(1,
                    flick.contentY / Math.max(1, flick.contentHeight - flick.height)))
                color: Theme.alpha(Theme.fg, 0.28)
            }

            Text {
                anchors.centerIn: parent
                visible: root.filtered.length === 0
                text: root.widget && root.widget.ready
                    ? "no listening " + root.proto.toUpperCase() + " ports"
                    : "scanning…"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        Text {
            width: parent.width
            visible: root.widget && root.widget.status !== ""
            text: root.widget ? root.widget.status : ""
            color: root.widget && root.widget.statusError ? Theme.red : Theme.teal
            font.family: Theme.font
            font.pixelSize: 9
            elide: Text.ElideRight
        }
    }
}
