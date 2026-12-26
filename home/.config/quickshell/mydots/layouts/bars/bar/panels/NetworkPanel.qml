import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// NetworkPanel.qml — link details plus a live throughput graph.
Item {
    id: root

    property var stats: ({})
    property var rxHist: []
    property var txHist: []

    readonly property int histLen: 46
    readonly property var wifi: stats.wifi !== undefined ? stats.wifi : null
    readonly property string ssid: wifi ? wifi.ssid : ""
    readonly property int signal: wifi && wifi.signal !== undefined && wifi.signal !== null ? wifi.signal : -1
    readonly property real rx: stats.rx !== undefined ? stats.rx : 0
    readonly property real tx: stats.tx !== undefined ? stats.tx : 0
    readonly property real peak: {
        let p = 1000
        for (let i = 0; i < root.rxHist.length; i++) {
            p = Math.max(p, root.rxHist[i] || 0, root.txHist[i] || 0)
        }
        return p
    }

    function human(bytes) {
        if (bytes < 1000) return Math.round(bytes) + " B/s"
        if (bytes < 1e6) return (bytes / 1000).toFixed(1) + " kB/s"
        if (bytes < 1e9) return (bytes / 1e6).toFixed(1) + " MB/s"
        return (bytes / 1e9).toFixed(2) + " GB/s"
    }

    function push() {
        const rx = root.rxHist.slice()
        const tx = root.txHist.slice()
        rx.push(root.rx)
        tx.push(root.tx)
        while (rx.length > root.histLen) rx.shift()
        while (tx.length > root.histLen) tx.shift()
        root.rxHist = rx
        root.txHist = tx
    }

    onStatsChanged: push()

    Component.onCompleted: {
        const a = []
        const b = []
        for (let i = 0; i < root.histLen; i++) {
            a.push(0)
            b.push(0)
        }
        root.rxHist = a
        root.txHist = b
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰖩"
            title: "Network"
            sub: root.wifi ? root.ssid : (root.stats.iface || "offline")
            meta: root.signal >= 0 ? root.signal + "% signal" : ""
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // signal -------------------------------------------------------
        Rectangle {
            width: parent.width
            height: 5
            radius: 2.5
            color: Theme.chip
            visible: root.signal >= 0

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.signal / 100))
                height: parent.height
                radius: 2.5
                color: root.signal >= 60 ? Theme.green : (root.signal >= 35 ? Theme.yellow : Theme.red)
            }
        }

        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "Interface"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.stats.iface || "--"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "Address"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.stats.ip || "--"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        // throughput graph --------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "󰇚"
                color: Theme.teal
                font.family: Theme.font
                font.pixelSize: 13
            }
            Text {
                text: root.human(root.rx)
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "󰕒"
                color: Theme.yellow
                font.family: Theme.font
                font.pixelSize: 13
            }
            Text {
                text: root.human(root.tx)
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
        }

        Canvas {
            id: graph

            width: parent.width
            height: 64

            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const n = root.rxHist.length
                if (n < 2) return
                const peak = Math.max(1, root.peak)
                const dx = width / (n - 1)
                const yFor = (v) => height - Math.max(0, Math.min(1, v / peak)) * (height - 4)

                // baseline
                ctx.strokeStyle = Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)
                ctx.lineWidth = 1
                ctx.beginPath()
                ctx.moveTo(0, height - 0.5)
                ctx.lineTo(width, height - 0.5)
                ctx.stroke()

                // download area
                ctx.beginPath()
                ctx.moveTo(0, height)
                for (let i = 0; i < n; i++) {
                    ctx.lineTo(i * dx, yFor(root.rxHist[i] || 0))
                }
                ctx.lineTo(width, height)
                ctx.closePath()
                ctx.fillStyle = Qt.rgba(Theme.teal.r, Theme.teal.g, Theme.teal.b, 0.16)
                ctx.fill()

                // download line
                ctx.beginPath()
                for (let i = 0; i < n; i++) {
                    const x = i * dx
                    const y = yFor(root.rxHist[i] || 0)
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.strokeStyle = Qt.rgba(Theme.teal.r, Theme.teal.g, Theme.teal.b, 1)
                ctx.lineWidth = 1.6
                ctx.stroke()

                // upload line
                ctx.beginPath()
                for (let i = 0; i < n; i++) {
                    const x = i * dx
                    const y = yFor(root.txHist[i] || 0)
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.strokeStyle = Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 1)
                ctx.lineWidth = 1.4
                ctx.stroke()
            }

            Connections {
                target: root
                function onRxHistChanged() { graph.requestPaint() }
                function onTxHistChanged() { graph.requestPaint() }
            }
        }

        RowLayout {
            width: parent.width

            Text {
                text: "down / up, last " + Math.round(root.histLen * 2) + "s"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "peak " + root.human(root.peak)
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 10
            }
        }
    }
}
