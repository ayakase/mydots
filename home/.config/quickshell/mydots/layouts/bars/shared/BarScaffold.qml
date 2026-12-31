// BarScaffold.qml — shared runtime around a code-defined top bar.
//
// A bar layout is a small QML file whose root is BarScaffold. It configures
// the band metrics and declares its own content (rows, zones, pills, widgets);
// BarScaffold owns the transparent full-screen layer-shell window, the merged
// blob backdrop, dropdown panels registered by BarWidget children, input mask
// and the shared notification/mail actions.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "../../../core"
import "."

PanelWindow {
    id: root

    required property var modelData

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins.top: 0
    margins.bottom: 0
    margins.left: 0
    margins.right: 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-morph"

    // ── layout metrics chosen by each bar layout ────────────────────────
    property real bandHeight: 43
    property real edgeInset: 20
    property real itemSpacing: 6
    property real sectionGap: 6
    property real panelRadius: 32
    property color fillColor: Theme.bg
    property color borderColor: Theme.line
    // true: solid full-width bar strip merged with panels via BlobBackdrop.
    // false: transparent band (floating pills); panels draw their own card.
    property bool barSurface: true

    // Bar layout children are placed in the top band.
    default property alias content: bandHost.data

    readonly property var stats: SystemStats.stats

    // Registered dropdown panels (BarWidget children add themselves here).
    property var panelList: []
    property var activeDrop: null

    function addPanel(id, meta, anchorItem) {
        const next = (root.panelList || []).filter(e => e && e.id !== id)
        next.push({ id: id, meta: meta, anchor: anchorItem })
        root.panelList = next
    }

    function removePanel(id, anchorItem) {
        const cur = root.panelList || []
        let changed = false
        const next = []
        for (let i = 0; i < cur.length; ++i) {
            const e = cur[i]
            if (e && e.id === id && e.anchor === anchorItem) {
                changed = true
                continue
            }
            next.push(e)
        }
        if (changed) root.panelList = next
    }

    function refreshActiveDrop() {
        const list = dropHost ? dropHost.children : []
        root.activeDrop = null
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].panelId === Panels.active) {
                root.activeDrop = list[i]
                break
            }
        }
    }

    Connections {
        target: Panels
        function onActiveChanged() { root.refreshActiveDrop() }
    }
    onPanelListChanged: Qt.callLater(root.refreshActiveDrop)
    onBandHeightChanged: ShellLayout.setBarHeight(Math.round(root.bandHeight))
    onBarSurfaceChanged: ShellLayout.setBarSurface(root.barSurface)

    Component.onCompleted: {
        ShellLayout.setBarHeight(Math.round(root.bandHeight))
        ShellLayout.setBarSurface(root.barSurface)
        Qt.callLater(root.refreshActiveDrop)
    }

    mask: Region {
        x: 0
        y: 0
        width: root.width
        height: root.bandHeight
        Region {
            x: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobX : 0
            y: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobY : root.bandHeight
            width: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobW : 0
            height: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobH : 0
        }
    }

    // ── panel open/close helpers ────────────────────────────────────────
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
        if (!id) return
        if (Panels.active === id) Panels.close()
        else Panels.open(id)
    }

    function toggleNotifications() {
        if (!notifProc.running) notifProc.running = true
    }

    function openMail() {
        if (!mailProc.running) mailProc.running = true
    }

    Process {
        id: notifProc
        command: ["qs", "-c", "mydots", "ipc", "call", "notifications", "bell"]
    }

    Process {
        id: mailProc
        command: ["qs", "-c", "mydots", "ipc", "call", "mail", "toggle"]
    }

    Timer {
        id: hoverOpenTimer
        interval: Motion.hoverIn
        property string panelId: ""
        onTriggered: Panels.open(panelId)
    }

    Timer {
        id: hoverCloseTimer
        interval: Motion.hoverOut
        property string panelId: ""
        onTriggered: {
            if (Panels.active === panelId && !Panels.hold) Panels.close()
        }
    }

    // ── merged blob backdrop (opaque-bar layouts only) ──────────────────
    Loader {
        id: backdropLoader

        anchors.fill: parent
        active: root.barSurface
        sourceComponent: Component {
            BlobBackdrop {
                anchors.fill: parent
                dropLayer: dropHost
                busy: Panels.busy
                barHeight: root.bandHeight
                barRadius: 0
                panelRadius: root.panelRadius
                smoothing: 20
                borderWidth: 1
                fillColor: root.fillColor
                borderColor: root.borderColor
            }
        }
    }

    // ── bar content band (filled by each bar layout) ────────────────────
    Item {
        id: bandHost

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.bandHeight
    }

    // ── dropdown panels registered by BarWidget children ────────────────
    Item {
        id: dropHost

        anchors.fill: parent

        Repeater {
            model: root.barSurface ? root.panelList : []

            delegate: BandDrop {
                id: pop

                required property var modelData
                readonly property var meta: pop.modelData ? pop.modelData.meta : null

                panelId: String(pop.modelData && pop.modelData.id ? pop.modelData.id : "")
                anchorItem: pop.modelData ? pop.modelData.anchor : null
                barBottom: root.bandHeight
                panelWidth: pop.meta && pop.meta.panelWidth ? pop.meta.panelWidth : 420

                Loader {
                    id: panelLoader

                    width: parent ? parent.width : 0
                    height: item ? item.implicitHeight : 0
                    source: pop.meta && pop.meta.panel ? pop.meta.panel : ""

                    onLoaded: {
                        if (!item || !pop.meta) return
                        if (pop.meta.panelWidget) {
                            item.widget = Qt.binding(function() {
                                return pop.anchorItem ? pop.anchorItem.widget : null
                            })
                        }
                        if (pop.meta.panelStats) {
                            item.stats = Qt.binding(function() {
                                return root.stats
                            })
                        }
                        if (pop.meta.panelGetsId) item.panelId = pop.panelId
                    }
                }
            }
        }

        Repeater {
            model: root.barSurface ? [] : root.panelList

            delegate: SimpleDrop {
                id: pop

                required property var modelData
                readonly property var meta: pop.modelData ? pop.modelData.meta : null

                panelId: String(pop.modelData && pop.modelData.id ? pop.modelData.id : "")
                anchorItem: pop.modelData ? pop.modelData.anchor : null
                barBottom: root.bandHeight
                panelWidth: pop.meta && pop.meta.panelWidth ? pop.meta.panelWidth : 420
                fillColor: root.fillColor
                borderColor: root.borderColor
                panelRadius: root.panelRadius
                contentHeight: bodyLoader.item ? bodyLoader.item.implicitHeight : 0

                Loader {
                    id: bodyLoader

                    width: parent ? parent.width : 0
                    height: item ? item.implicitHeight : 0
                    source: pop.meta && pop.meta.panel ? pop.meta.panel : ""

                    onLoaded: {
                        if (!item || !pop.meta) return
                        if (pop.meta.panelWidget) {
                            item.widget = Qt.binding(function() {
                                return pop.anchorItem ? pop.anchorItem.widget : null
                            })
                        }
                        if (pop.meta.panelStats) {
                            item.stats = Qt.binding(function() {
                                return root.stats
                            })
                        }
                        if (pop.meta.panelGetsId) item.panelId = pop.panelId
                    }
                }
            }
        }
    }

    WallpaperPanel {
        id: wallpaperPanel
        targetScreen: root.screen
    }
}
