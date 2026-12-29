// layouts/bars/bar/Bar.qml — the data-driven top bar.
//
// The layout comes from core/BarConfig.qml (bar.json): an ordered item list
// with widgets, separators and flexible spacers. Items marked pin:"center" are
// kept at the true horizontal centre; the rest flow either side of it (or
// across the whole bar when nothing is pinned).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "."
import "panels"
import "widgets"
import "../../../core"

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

    readonly property var style: BarConfig.activeStyle
    readonly property real bandHeight: BarConfig.activeHeight
    readonly property real edgeInset: Number(style.edgeInset !== undefined ? style.edgeInset : 20)
    readonly property real itemSpacing: Number(style.spacing !== undefined ? style.spacing : 6)
    readonly property real panelRadius: Number(style.panelRadius !== undefined ? style.panelRadius : 28)

    readonly property var allItems: BarConfig.activeItems
    readonly property var split: root.computeSplit(root.allItems)
    readonly property var panelItems: root.computePanelItems(root.allItems)
    readonly property bool isEditScreen: BarEdit.targetScreen === ""
        || (screen && String(screen.name) === BarEdit.targetScreen)
    readonly property bool isEditTarget: BarEdit.open && root.isEditScreen
    readonly property bool layoutOverflow: {
        if (root.split.hasPinned) {
            const centerW = centerRow.implicitWidth
            const half = Math.max(0, (root.width - centerW) / 2
                - root.edgeInset - root.itemSpacing)
            return leftRow.implicitWidth > half || rightRow.implicitWidth > half
                || centerW > root.width
        }
        const avail = Math.max(0, root.width - 2 * root.edgeInset)
        return flowRow.implicitWidth > avail + 1
    }

    // Only the active layout owns widget instances: hidden zones get an empty
    // model so secondary Repeaters never instantiate duplicate widgets.
    readonly property var emptyItems: []
    readonly property var leftModel: root.split.hasPinned ? root.split.left : root.emptyItems
    readonly property var pinnedModel: root.split.hasPinned ? root.split.pinned : root.emptyItems
    readonly property var rightModel: root.split.hasPinned ? root.split.right : root.emptyItems
    readonly property var flowModel: root.split.hasPinned ? root.emptyItems : root.split.left
    readonly property bool hasFlexSpacer: {
        const arr = root.split.left
        for (let i = 0; i < arr.length; ++i) {
            const it = arr[i]
            if (it && it.type === "spacer" && it.width === undefined
                    && Number(it.flex !== undefined ? it.flex : 1) > 0) return true
        }
        return false
    }
    property var slotMap: ({})

    function computeSplit(list) {
        const arr = Array.isArray(list) ? list : []
        const pinned = []
        const left = []
        const right = []
        let seenPin = false
        let hasPin = false
        for (let i = 0; i < arr.length; ++i) {
            const it = arr[i]
            if (!it || typeof it !== "object") continue
            if (it.pin === "center") {
                hasPin = true
                seenPin = true
                if (it.visible !== false) pinned.push(it)
                continue
            }
            if (it.visible === false) continue
            if (seenPin) right.push(it)
            else left.push(it)
        }
        return { pinned: pinned, left: left, right: right, hasPinned: hasPin }
    }

    function computePanelItems(list) {
        const out = []
        const arr = Array.isArray(list) ? list : []
        for (let i = 0; i < arr.length; ++i) {
            const it = arr[i]
            if (!it || it.visible === false) continue
            const meta = WidgetRegistry.entry(it.type)
            if (meta && meta.panel) out.push(it)
        }
        return out
    }

    function registerSlot(id, slot) {
        if (!id || !slot) return
        const m = Object.assign({}, root.slotMap)
        m[id] = slot
        root.slotMap = m
    }

    function unregisterSlot(id, slot) {
        if (!id || root.slotMap[id] !== slot) return
        const m = Object.assign({}, root.slotMap)
        delete m[id]
        root.slotMap = m
    }

    // the open panel (or null) for the window input mask
    property Item activeDrop: null
    function refreshActiveDrop() {
        const list = dropLayer ? dropLayer.children : []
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
    onIsEditTargetChanged: {
        if (root.isEditTarget) BarEdit.coordRoot = barEditor
        root.refreshActiveDrop()
    }
    Binding {
        target: BarEdit
        property: "barOverflow"
        value: root.layoutOverflow
        when: root.isEditTarget
    }
    Component.onCompleted: {
        if (root.isEditTarget) BarEdit.coordRoot = barEditor
        Qt.callLater(root.refreshActiveDrop)
    }
    Component.onDestruction: {
        if (BarEdit.coordRoot === barEditor) BarEdit.coordRoot = null
    }

    mask: Region {
        x: 0
        y: 0
        width: root.width
        height: root.isEditTarget ? root.height : root.bandHeight
        Region {
            x: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobX : 0
            y: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobY : root.bandHeight
            width: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobW : 0
            height: root.activeDrop && root.activeDrop.open ? root.activeDrop.blobH : 0
        }
    }

    readonly property var stats: SystemStats.stats

    function hoverOpen(id) {
        if (BarEdit.open) return
        hoverCloseTimer.stop()
        if (Panels.active === id) {
            Panels.hold = true
            return
        }
        hoverOpenTimer.panelId = id
        hoverOpenTimer.restart()
    }

    function hoverLeave(id) {
        if (BarEdit.open) return
        hoverOpenTimer.stop()
        Panels.hold = false
        hoverCloseTimer.panelId = id
        hoverCloseTimer.restart()
    }

    function togglePanel(id) {
        if (!id || BarEdit.open) return
        if (Panels.active === id) Panels.close()
        else Panels.open(id)
    }

    function toggleNotifications() {
        if (BarEdit.open) return
        if (!notifHistoryProc.running) notifHistoryProc.running = true
    }

    function openMail() {
        if (BarEdit.open) return
        if (!mailToggleProc.running) mailToggleProc.running = true
    }

    Process {
        id: notifHistoryProc
        command: ["qs", "-c", "mydots", "ipc", "call", "notifications", "bell"]
    }

    Process {
        id: mailToggleProc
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

    // ── one merged blob background: bar + any open panel(s) ────────────
    BlobBackdrop {
        id: backdrop

        anchors.fill: parent
        dropLayer: dropLayer
        busy: Panels.busy
        barHeight: root.bandHeight
        // square/flat top bar (no rounded bottom corners); dropdown blobs
        // still get their own panelRadius fillets
        barRadius: 0
        panelRadius: root.panelRadius
        smoothing: 20
        borderWidth: 1
        fillColor: Theme.bg
        borderColor: Theme.line
    }

    // ── bar widgets live inside the top band strip ─────────────────────
    Item {
        id: barContent

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.bandHeight

        // Pinned-centre layout (default: workspaces stay at true centre).
        Item {
            id: pinnedLeftZone

            visible: root.split.hasPinned
            anchors.left: parent.left
            anchors.leftMargin: root.edgeInset
            anchors.verticalCenter: parent.verticalCenter
            width: root.split.hasPinned
                ? Math.max(0, (parent.width - centerZone.width) / 2 - root.edgeInset - root.itemSpacing)
                : 0
            height: parent.height

            RowLayout {
                id: leftRow

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                height: implicitHeight
                spacing: root.itemSpacing

                Repeater {
                    model: root.leftModel

                    delegate: BarEntry {
                        required property var modelData

                        itemData: modelData
                        bar: root
                        style: root.style
                    }
                }
            }
        }

        Item {
            id: centerZone

            visible: root.split.hasPinned
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: centerRow.implicitWidth
            height: parent.height

            RowLayout {
                id: centerRow

                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                spacing: root.itemSpacing

                Repeater {
                    model: root.pinnedModel

                    delegate: BarEntry {
                        required property var modelData

                        itemData: modelData
                        bar: root
                        style: root.style
                    }
                }
            }
        }

        Item {
            id: pinnedRightZone

            visible: root.split.hasPinned
            anchors.right: parent.right
            anchors.rightMargin: root.edgeInset
            anchors.verticalCenter: parent.verticalCenter
            width: pinnedLeftZone.width
            height: parent.height

            RowLayout {
                id: rightRow

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                height: implicitHeight
                spacing: root.itemSpacing

                Repeater {
                    model: root.rightModel

                    delegate: BarEntry {
                        required property var modelData

                        itemData: modelData
                        bar: root
                        style: root.style
                    }
                }
            }
        }

        // Unpinned layout: a single flow row across the bar. Use spacer items
        // in the schema to create groups / gaps.
        Item {
            id: unpinnedZone

            visible: !root.split.hasPinned
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.edgeInset
            anchors.rightMargin: root.edgeInset
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height

            RowLayout {
                id: flowRow

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.hasFlexSpacer ? parent.width : implicitWidth
                height: implicitHeight
                spacing: root.itemSpacing

                Repeater {
                    model: root.flowModel

                    delegate: BarEntry {
                        required property var modelData

                        itemData: modelData
                        bar: root
                        style: root.style
                    }
                }
            }
        }
    }

    // ── dropdown panels generated from the schema ──────────────────────
    Item {
        id: dropLayer

        visible: !BarConfig.editing
        anchors.fill: parent

        Repeater {
            model: root.panelItems

            delegate: BandDrop {
                id: pop

                required property var modelData
                readonly property var meta: WidgetRegistry.entry(
                    String(modelData && modelData.type ? modelData.type : ""))

                panelId: String(modelData && modelData.id ? modelData.id : "")
                anchorItem: root.slotMap[panelId] || null
                barBottom: root.bandHeight
                panelWidth: meta && meta.panelWidth ? meta.panelWidth : 420

                Loader {
                    id: panelLoader

                    width: parent ? parent.width : 0
                    height: item ? item.implicitHeight : 0
                    source: pop.meta && pop.meta.panel ? pop.meta.panel : ""

                    onLoaded: {
                        if (!item || !pop.meta) return
                        if (pop.meta.panelWidget) {
                            item.widget = Qt.binding(function() {
                                const s = root.slotMap[pop.panelId]
                                return s ? s.widget : null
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

    BarEditor {
        id: barEditor
        active: root.isEditScreen
    }

    WallpaperPanel {
        id: wallpaperPanel
        targetScreen: root.screen
    }
}
