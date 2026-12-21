// themes/sakura/Bar.qml — Sakura top bar: a hanging center notch with the
// clock and workspaces, plus two floating soft-pink pods for the widgets.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "."
import "../../core"
import "../../core/panels"
import "../../core/widgets"

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: 0
    margins.left: 0
    margins.right: 0
    implicitHeight: Theme.barHeight
    color: "transparent"

    readonly property var stats: SystemStats.stats
    readonly property real vol: SystemStats.vol
    readonly property bool volMuted: SystemStats.volMuted
    readonly property real micLevel: SystemStats.micLevel
    readonly property bool micMuted: SystemStats.micMuted

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    function hoverOpen(id) {
        hoverCloseTimer.stop()
        if (Panels.active === id) {
            Panels.hold = true
            return
        }
        hoverOpenTimer.panelId = id
        hoverOpenTimer.restart()
    }

    function hoverLeave(id) {
        hoverOpenTimer.stop()
        Panels.hold = false
        hoverCloseTimer.panelId = id
        hoverCloseTimer.restart()
    }

    function togglePanel(id) {
        if (Panels.active === id) Panels.close()
        else Panels.open(id)
    }

    Timer {
        id: hoverOpenTimer
        interval: 80
        property string panelId: ""
        onTriggered: Panels.open(panelId)
    }

    Timer {
        id: hoverCloseTimer
        interval: 280
        property string panelId: ""
        onTriggered: {
            if (Panels.active === panelId && !Panels.hold) Panels.close()
        }
    }

    IpcHandler {
        target: "panels"
        function toggle(id: string) { Panels.toggle(id) }
        function close() { Panels.close() }
        function state(): string { return Panels.active }
    }

    IpcHandler {
        target: "openrouter"
        function toggle() { root.togglePanel("openrouter") }
        function state(): string {
            return JSON.stringify({
                pill: orWidget.pillText,
                open: orPop.open,
                visible: orPop.open
            })
        }
    }

    // ── left pod ────────────────────────────────────────────────────────
    Rectangle {
        id: leftPod

        x: 10
        y: 8
        height: 34
        width: leftRow.implicitWidth + 24
        radius: 17
        border.width: 1
        border.color: Theme.accentSoft

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#fffafc" }
            GradientStop { position: 1.0; color: "#ffe9f0" }
        }

        // soft top gloss, rounded to the pod silhouette
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        RowLayout {
            id: leftRow
            anchors.centerIn: parent
            spacing: 2

            SakuraSlot {
                id: sysSlot
                onHovered: (active) => active ? root.hoverOpen("system") : root.hoverLeave("system")
                onClicked: root.togglePanel("system")
                Battery {}
                Cpu { stats: root.stats }
                Memory { stats: root.stats }
                Temps { stats: root.stats }
                Fan { stats: root.stats }
            }

            SakuraSlot {
                id: powerSlot
                onHovered: (active) => active ? root.hoverOpen("power") : root.hoverLeave("power")
                onClicked: powerWidget.cycle()
                PowerProfiles { id: powerWidget }
            }

            SakuraSlot {
                id: caffeineSlot
                onHovered: (active) => active ? root.hoverOpen("caffeine") : root.hoverLeave("caffeine")
                onClicked: caffeineWidget.toggle()
                Caffeine { id: caffeineWidget }
            }

            SakuraSlot {
                id: mediaSlot
                onHovered: (active) => active ? root.hoverOpen("media") : root.hoverLeave("media")
                onClicked: mediaWidget.toggle()
                onWheeled: (delta) => mediaWidget.seek(delta > 0 ? 1 : -1)
                Media { id: mediaWidget }
                Cava { id: cavaWidget }
            }
        }
    }

    Canvas {
        id: ears

        x: notch.x
        y: 0
        width: notch.width
        height: 22
        z: notch.z - 1
        antialiasing: true
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (width <= 0) return

            const w = width
            const grad = ctx.createLinearGradient(0, 0, 0, 22)
            grad.addColorStop(0.0, "#ffd2e1")
            grad.addColorStop(1.0, "#ffe6ee")
            const stroke = "rgba(232, 106, 146, 0.42)"
            const inner = ctx.createLinearGradient(0, 3, 0, 18)
            inner.addColorStop(0.0, "rgba(232, 106, 146, 0.38)")
            inner.addColorStop(1.0, "rgba(232, 106, 146, 0.04)")

            function ear(cx, lean) {
                // outer ear: tall rounded ear leaning slightly outwards
                ctx.beginPath()
                ctx.moveTo(cx - 5.5, 20)
                ctx.bezierCurveTo(cx - 7.0 + lean, 12, cx - 5.4 + lean * 2.0, 1.5, cx + lean * 2.0, 1.5)
                ctx.bezierCurveTo(cx + 5.4 + lean * 2.0, 1.5, cx + 7.0 + lean, 12, cx + 5.5, 20)
                ctx.closePath()
                ctx.fillStyle = grad
                ctx.fill()
                ctx.strokeStyle = stroke
                ctx.lineWidth = 1
                ctx.stroke()

                // inner ear
                ctx.beginPath()
                ctx.moveTo(cx - 2.4, 19)
                ctx.bezierCurveTo(cx - 3.2 + lean, 12, cx - 2.2 + lean * 1.6, 6.5, cx + lean * 1.6, 6.5)
                ctx.bezierCurveTo(cx + 2.2 + lean * 1.6, 6.5, cx + 3.2 + lean, 12, cx + 2.4, 19)
                ctx.closePath()
                ctx.fillStyle = inner
                ctx.fill()
            }

            ear(22, -2.0)
            ear(w - 22, 2.0)
        }
    }

    // ── center hanging notch with bunny ears ────────────────────────────
    // Ears are drawn behind the pill silhouette so they tuck cleanly under
    // the rounded corners; the pill stays on the same baseline as the pods.
    Rectangle {
        id: notch

        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        width: notchRow.implicitWidth + 44
        height: 32
        radius: 16
        border.width: 1
        border.color: Theme.accentSoft

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#ffd9e6" }
            GradientStop { position: 0.55; color: "#ffeaf1" }
            GradientStop { position: 1.0; color: "#fff4f8" }
        }

        // gloss highlight matching the pill silhouette
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        RowLayout {
            id: notchRow
            anchors.centerIn: parent
            spacing: 10

            SakuraSlot {
                id: clockSlot
                spacing: 6
                onHovered: (active) => active ? root.hoverOpen("clock") : root.hoverLeave("clock")
                onClicked: root.togglePanel("clock")
                Text {
                    text: Qt.formatDateTime(clock.date, "hh:mm")
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.bold: true
                }
                Text {
                    text: Qt.formatDateTime(clock.date, "ddd dd/MM")
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 11
                }
            }

            Rectangle {
                width: 1
                height: 18
                color: Theme.accentSoft
            }

            SakuraSlot {
                id: wsSlot
                spacing: 5
                onHovered: (active) => active ? root.hoverOpen("workspaces") : root.hoverLeave("workspaces")
                onClicked: root.togglePanel("workspaces")

                Row {
                    spacing: 5
                    Repeater {
                        model: Hyprland.workspaces
                        delegate: Rectangle {
                            required property var modelData
                            width: 22
                            height: 22
                            radius: 11
                            color: modelData.focused
                                ? Theme.accent
                                : (modelData.active ? Theme.chip : Qt.rgba(1, 1, 1, 0.5))
                            border.width: 1
                            border.color: modelData.focused ? Theme.accent : Theme.accentSoft

                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.id
                                color: modelData.focused ? Theme.on : Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.activate()
                            }
                        }
                    }
                }
            }

            Text {
                text: "❀"
                color: Theme.accent
                opacity: 0.85
                font.family: Theme.font
                font.pixelSize: 14
            }
        }
    }

    // ── right pod ───────────────────────────────────────────────────────
    Rectangle {
        id: rightPod

        anchors.right: parent.right
        anchors.rightMargin: 10
        y: 8
        height: 34
        width: rightRow.implicitWidth + 24
        radius: 17
        border.width: 1
        border.color: Theme.accentSoft

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#fffafc" }
            GradientStop { position: 1.0; color: "#ffe9f0" }
        }

        // soft top gloss, rounded to the pod silhouette
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.55) }
                GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.0) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }

        RowLayout {
            id: rightRow
            anchors.centerIn: parent
            spacing: 2

            SakuraSlot {
                id: orSlot
                onHovered: (active) => active ? root.hoverOpen("openrouter") : root.hoverLeave("openrouter")
                onClicked: root.togglePanel("openrouter")
                OpenRouter {
                    id: orWidget
                    onActivated: root.togglePanel("openrouter")
                }
            }

            SakuraSlot {
                id: btSlot
                onHovered: (active) => active ? root.hoverOpen("bluetooth") : root.hoverLeave("bluetooth")
                onClicked: btWidget.openManager()
                Bluetooth { id: btWidget }
            }

            SakuraSlot {
                id: quickSlot
                spacing: 8
                onHovered: (active) => active ? root.hoverOpen("quick") : root.hoverLeave("quick")
                onClicked: root.togglePanel("quick")
                Backlight { stats: root.stats }
                Volume { level: root.vol; muted: root.volMuted }
                Mic { level: root.micLevel; muted: root.micMuted }
                Updates { id: updatesWidget }
                KeybindHint {}
            }

            SakuraSlot {
                id: netSlot
                onHovered: (active) => active ? root.hoverOpen("network") : root.hoverLeave("network")
                onClicked: root.togglePanel("network")
                Network { stats: root.stats }
            }

            SakuraSlot {
                visible: privacy.active
                Privacy { id: privacy }
            }

            SakuraSlot {
                id: traySlot
                visible: trayWidget.implicitWidth > 0
                onHovered: (active) => active ? root.hoverOpen("tray") : root.hoverLeave("tray")
                onClicked: root.togglePanel("tray")
                Tray { id: trayWidget }
            }
        }
    }

    // ── dropdown panels ─────────────────────────────────────────────────
    SakuraDrop {
        id: orPop
        panelId: "openrouter"
        targetScreen: root.screen
        anchorItem: orSlot
        panelWidth: 470
        OpenRouterPanel { widget: orWidget }
    }

    SakuraDrop {
        id: sysPop
        panelId: "system"
        targetScreen: root.screen
        anchorItem: sysSlot
        panelWidth: 420
        SystemPanel { stats: root.stats }
    }

    SakuraDrop {
        id: clockPop
        panelId: "clock"
        targetScreen: root.screen
        anchorItem: clockSlot
        panelWidth: 360
        ClockPanel {}
    }

    SakuraDrop {
        id: mediaPop
        panelId: "media"
        targetScreen: root.screen
        anchorItem: mediaSlot
        panelWidth: 340
        MediaPanel {}
    }

    SakuraDrop {
        id: netPop
        panelId: "network"
        targetScreen: root.screen
        anchorItem: netSlot
        panelWidth: 420
        NetworkPanel { stats: root.stats }
    }

    SakuraDrop {
        id: powerPop
        panelId: "power"
        targetScreen: root.screen
        anchorItem: powerSlot
        panelWidth: 400
        PowerPanel { widget: powerWidget }
    }

    SakuraDrop {
        id: caffPop
        panelId: "caffeine"
        targetScreen: root.screen
        anchorItem: caffeineSlot
        panelWidth: 360
        CaffeinePanel { widget: caffeineWidget }
    }

    SakuraDrop {
        id: wsPop
        panelId: "workspaces"
        targetScreen: root.screen
        anchorItem: wsSlot
        panelWidth: 470
        WorkspacePanel {}
    }

    SakuraDrop {
        id: btPop
        panelId: "bluetooth"
        targetScreen: root.screen
        anchorItem: btSlot
        panelWidth: 300
        BluetoothPanel { widget: btWidget }
    }

    SakuraDrop {
        id: quickPop
        panelId: "quick"
        targetScreen: root.screen
        anchorItem: quickSlot
        panelWidth: 380
        QuickPanel {
            vol: root.vol
            volMuted: root.volMuted
            mic: root.micLevel
            micMuted: root.micMuted
            backlight: root.stats.backlight !== undefined && root.stats.backlight !== null
                ? root.stats.backlight : 0
            updatesLabel: updatesWidget.label
        }
    }

    SakuraDrop {
        id: trayPop
        panelId: "tray"
        targetScreen: root.screen
        anchorItem: traySlot
        panelWidth: 320
        TrayPanel {}
    }
}
