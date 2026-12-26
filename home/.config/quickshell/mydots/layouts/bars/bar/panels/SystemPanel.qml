import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../../../../core"
import "."

// SystemPanel.qml — btop-ish live view: battery, CPU graph, memory, temps,
// a fan that actually spins with its RPM and the backlight level.
Item {
    id: root

    property var stats: ({})
    property var cpuHist: []
    property real fanAngle: 0

    readonly property int histLen: 30
    readonly property var dev: UPower.displayDevice
    readonly property bool ready: dev && dev.ready
    readonly property real pct: ready
        ? (dev.percentage <= 1 ? dev.percentage * 100 : dev.percentage) : -1
    readonly property bool plugged: ready && (dev.state === UPowerDeviceState.Charging
        || dev.state === UPowerDeviceState.FullyCharged)
    readonly property string stateText: {
        if (!ready) return "--"
        if (dev.state === UPowerDeviceState.Charging) return "charging"
        if (dev.state === UPowerDeviceState.FullyCharged) return "full"
        if (dev.state === UPowerDeviceState.Discharging) return "on battery"
        return "idle"
    }
    readonly property var temps: stats.temps !== undefined ? stats.temps : [null, null, null]
    readonly property var fans: stats.fans !== undefined ? stats.fans : [0, 0]
    readonly property int memPct: stats.mem_pct !== undefined ? stats.mem_pct : 0
    readonly property int cpuPct: stats.cpu !== undefined ? stats.cpu : 0
    readonly property int fanRpm: Math.max(root.fans[0] || 0, root.fans[1] || 0)
    readonly property string uptime: {
        const s = root.stats.uptime || 0
        const d = Math.floor(s / 86400)
        const h = Math.floor((s % 86400) / 3600)
        const m = Math.floor((s % 3600) / 60)
        if (d > 0) return d + "d " + h + "h"
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }
    readonly property var load: root.stats.load !== undefined ? root.stats.load : [0, 0, 0]

    function tempColour(v) {
        if (v === null || v === undefined) return Theme.muted
        if (v >= 90) return Theme.red
        if (v >= 80) return Theme.yellow
        return Theme.fg
    }

    onStatsChanged: {
        const h = root.cpuHist.slice()
        h.push(root.cpuPct)
        while (h.length > root.histLen) h.shift()
        root.cpuHist = h
    }

    Component.onCompleted: {
        const h = []
        for (let i = 0; i < root.histLen; i++) h.push(0)
        root.cpuHist = h
    }

    // fan spin speed follows the rpm
    Timer {
        interval: 80
        repeat: true
        running: root.fanRpm > 0
        onTriggered: root.fanAngle = (root.fanAngle + 4 + root.fanRpm / 140) % 360
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰍛"
            title: "System"
            sub: "live sensors"
            meta: Math.round(root.cpuPct) + "% cpu"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // battery ------------------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "Battery"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: root.ready ? Math.round(root.pct) + "%" : "--"
                color: root.pct >= 0 && root.pct <= 15 && !root.plugged ? Theme.red : Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.stateText
                color: root.plugged ? Theme.green : Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        Rectangle {
            width: parent.width
            height: 5
            radius: 2.5
            color: Theme.chip

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.pct / 100))
                height: parent.height
                radius: 2.5
                color: root.pct <= 15 && !root.plugged ? Theme.red : Theme.green

                Behavior on width {
                    NumberAnimation { duration: Motion.dur(Motion.slow); easing.type: Motion.enter }
                }
            }
        }

        // cpu: btop style history graph ---------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "CPU"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: Math.round(root.cpuPct) + "%"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Text {
                text: {
                    const t = root.temps[0]
                    return t === null || t === undefined ? "--" : t + "°C"
                }
                color: root.tempColour(root.temps[0])
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        Canvas {
            id: cpuGraph

            width: parent.width
            height: 36
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const n = root.cpuHist.length
                if (n < 2) return
                const dx = width / (n - 1)
                const yFor = (v) => height - Math.max(0, Math.min(1, v / 100)) * (height - 2)

                // 50% guide
                ctx.strokeStyle = Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12)
                ctx.lineWidth = 1
                ctx.beginPath()
                ctx.moveTo(0, yFor(50))
                ctx.lineTo(width, yFor(50))
                ctx.stroke()

                // filled area
                ctx.beginPath()
                ctx.moveTo(0, height)
                for (let i = 0; i < n; i++) {
                    ctx.lineTo(i * dx, yFor(root.cpuHist[i] || 0))
                }
                ctx.lineTo(width, height)
                ctx.closePath()
                ctx.fillStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                ctx.fill()

                // line
                ctx.beginPath()
                for (let i = 0; i < n; i++) {
                    const x = i * dx
                    const y = yFor(root.cpuHist[i] || 0)
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.strokeStyle = root.cpuPct >= 80 ? Theme.red : Theme.accent
                ctx.lineWidth = 1.6
                ctx.stroke()
            }

            Connections {
                target: root
                function onCpuHistChanged() { cpuGraph.requestPaint() }
            }
        }

        // memory -------------------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "Memory"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: (root.stats.mem_used !== undefined ? root.stats.mem_used.toFixed(1) : "--")
                    + " / " + (root.stats.mem_total !== undefined ? root.stats.mem_total.toFixed(1) : "--") + " GB"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Text {
                text: Math.round(root.memPct) + "%"
                color: root.memPct >= 90 ? Theme.red : Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        Rectangle {
            width: parent.width
            height: 5
            radius: 2.5
            color: Theme.chip

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.memPct / 100))
                height: parent.height
                radius: 2.5
                color: root.memPct >= 90 ? Theme.red : Theme.teal

                Behavior on width {
                    NumberAnimation { duration: Motion.dur(Motion.slow); easing.type: Motion.enter }
                }
            }
        }

        // swap / temps -------------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "Swap"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: (root.stats.swap_used !== undefined ? root.stats.swap_used.toFixed(1) : "--")
                    + " / " + (root.stats.swap_total !== undefined ? root.stats.swap_total.toFixed(1) : "--") + " GB"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "GPU " + (root.temps[1] === null || root.temps[1] === undefined
                    ? "--" : root.temps[1] + "°C")
                color: root.tempColour(root.temps[1])
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: "iGPU " + (root.temps[2] === null || root.temps[2] === undefined
                    ? "--" : root.temps[2] + "°C")
                color: root.tempColour(root.temps[2])
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                text: "Uptime"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: root.uptime
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "load " + root.load[0] + "  " + root.load[1] + "  " + root.load[2]
                color: root.load[0] > 4 ? Theme.red : Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }

        // fan + backlight ---------------------------------------------
        RowLayout {
            width: parent.width
            spacing: 8

            Item {
                width: 14
                height: 14

                Text {
                    anchors.centerIn: parent
                    text: "󰈐"
                    color: root.fanRpm > 0 ? Theme.accent : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 12
                    rotation: root.fanAngle
                    transformOrigin: Item.Center
                }
            }
            Text {
                text: root.fanRpm === 0 ? "fans off"
                    : (root.fans[0] || 0) + " / " + (root.fans[1] || 0) + " RPM"
                color: root.fanRpm === 0 ? Theme.muted : Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "backlight " + (root.stats.backlight !== undefined && root.stats.backlight !== null
                    ? root.stats.backlight + "%" : "--")
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }
        }
    }
}
