// BarEditor.qml — in-shell drag-and-drop editor for the top bar variants.
//
// Edits a draft copy of bar.json (variants, style tokens, ordered items);
// nothing touches the live bar until Apply. Cancel, Escape or clicking the
// dimmed backdrop discards the draft.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "."
import "../../../core"

PanelWindow {
    id: root

    readonly property alias open: life.open
    readonly property alias lifeState: life.state
    readonly property alias lifeProgress: life.progress
    property Item contentRoot: overlay

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    visible: life.shown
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
    WlrLayershell.namespace: "quickshell-bar-editor"
    WlrLayershell.keyboardFocus: life.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property var draft: null
    property string selectedVariant: ""
    property string selectedItemId: ""
    property bool dirty: false
    property string errorText: ""
    property var chipRefs: ({})

    // drag state
    property bool dragActive: false
    property string dragKind: ""      // "item" | "palette"
    property int dragFrom: -1
    property string dragType: ""
    property real dragX: 0
    property real dragY: 0
    property bool dropValid: false
    property bool overTrash: false
    property int dropIndex: -1
    property real indicatorX: 0
    property real indicatorY: 0
    property real indicatorH: 0

    readonly property var variants: root.draft && root.draft.variants ? root.draft.variants : ({})
    readonly property var variantKeys: Object.keys(root.variants)
    readonly property var curVariant: root.variants[root.selectedVariant] || null
    readonly property var curItems: root.curVariant && Array.isArray(root.curVariant.items)
        ? root.curVariant.items : []
    readonly property var curStyle: root.curVariant && root.curVariant.style
        ? root.curVariant.style : BarConfig.defaultStyle()
    readonly property var selectedItem: {
        if (!root.selectedItemId) return null
        const arr = root.curItems
        for (let i = 0; i < arr.length; ++i)
            if (arr[i] && arr[i].id === root.selectedItemId) return arr[i]
        return null
    }
    readonly property int selectedIndex: {
        if (!root.selectedItemId) return -1
        const arr = root.curItems
        for (let i = 0; i < arr.length; ++i)
            if (arr[i] && arr[i].id === root.selectedItemId) return i
        return -1
    }
    readonly property var selectedMeta: root.selectedItem
        ? WidgetRegistry.entry(root.selectedItem.type) : null
    readonly property bool hasFlexSpacer: {
        const arr = root.curItems
        for (let i = 0; i < arr.length; ++i) {
            const it = arr[i]
            if (it && it.type === "spacer" && it.width === undefined
                    && Number(it.flex !== undefined ? it.flex : 1) > 0) return true
        }
        return false
    }
    readonly property var emptyItems: []
    readonly property real previewSpacing: Math.max(2, Math.min(12,
        Number(root.curStyle.spacing || 6)))
    readonly property real previewEdgeInset: Math.max(6, Math.min(28,
        Math.round(Number(root.curStyle.edgeInset || 0) * 0.8)))
    // Mirror the real bar split: items before the first centre pin belong to
    // the left edge, pinned items stay centred, and the rest sit on the right.
    readonly property var previewSplit: root.computePreviewSplit(root.curItems)
    readonly property bool previewHasPinned: root.previewSplit.hasPinned
    readonly property var previewLeft: root.previewSplit.left
    readonly property var previewPinned: root.previewSplit.pinned
    readonly property var previewRight: root.previewSplit.right
    readonly property var previewFlow: root.previewHasPinned ? root.emptyItems : root.curItems
    readonly property bool previewOverflow: {
        if (!root.previewHasPinned)
            return stripRow.implicitWidth > previewStrip.width + 1
        const centerW = centerRow.implicitWidth
        const half = Math.max(0, (previewStrip.width - centerW) / 2 - root.previewSpacing)
        return leftRow.implicitWidth > half || rightRow.implicitWidth > half
            || centerW > previewStrip.width
    }
    readonly property real previewSideScale: {
        if (!root.previewHasPinned) return 1
        const centerW = centerRow.implicitWidth
        const half = Math.max(1, (previewStrip.width - centerW) / 2 - root.previewSpacing)
        const need = Math.max(leftRow.implicitWidth, rightRow.implicitWidth)
        return need > half ? Math.max(0.45, half / need) : 1
    }

    SurfaceState {
        id: life
        openDuration: Motion.normal
        closeDuration: Motion.fast
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: {
            root.cancelDrag()
            if (BarConfig.previewing) BarConfig.cancelPreview()
            root.selectedItemId = ""
            root.errorText = ""
        }
    }

    // ── lifecycle ──────────────────────────────────────────────────────
    function openEditor() {
        if (life.open) return
        const base = BarConfig.clone(BarConfig.config)
        root.draft = base
        const active = base && base.variants && base.variants[base.active]
            ? base.active : (base && base.variants ? Object.keys(base.variants)[0] : "")
        root.selectedVariant = active || ""
        root.selectedItemId = ""
        root.errorText = ""
        root.dirty = false
        root.resetDrag()
        Panels.reset()
        root.syncRename()
        life.show()
        Qt.callLater(root.syncRename)
    }

    function cancel() {
        if (!life.open && !life.shown) return
        root.resetDrag()
        BarConfig.cancelPreview()
        life.hide()
    }

    function toggleEditor() {
        if (life.open) root.cancel()
        else root.openEditor()
    }

    function applyDraft() {
        if (!root.draft) return
        const err = root.validateDraft()
        if (err !== "") {
            root.errorText = err
            return
        }
        const next = root.prepareDraft()
        root.errorText = ""
        BarConfig.commitPreview(next)
        root.dirty = false
        root.resetDrag()
        life.hide()
    }

    function validateDraft() {
        if (!root.draft) return "Nothing to apply."
        const keys = root.variantKeys
        if (keys.length === 0) return "Add at least one variant before applying."
        if (!root.draft.variants[root.draft.active])
            return "The active variant is missing — pick one to use on the bar."
        for (let i = 0; i < keys.length; ++i) {
            const id = keys[i]
            const v = root.variants[id]
            const name = v && v.label ? v.label : id
            if (!v || !Array.isArray(v.items))
                return "Variant “" + name + "” has no item list."
            if (v.items.length === 0)
                return "Variant “" + name + "” is empty — add a widget or spacer first."
            for (let j = 0; j < v.items.length; ++j) {
                const it = v.items[j]
                if (!it || !WidgetRegistry.isValidType(it.type))
                    return "Variant “" + name + "” contains an unknown widget type."
                if (!it.id)
                    return "Variant “" + name + "” contains an item without an id."
            }
        }
        return ""
    }

    function prepareDraft() {
        const next = root.clone(root.draft)
        const keys = Object.keys(next.variants)
        if (!next.variants[next.active]) next.active = keys[0]
        for (let i = 0; i < keys.length; ++i) {
            const id = keys[i]
            const v = next.variants[id]
            const label = String(v.label || id).trim()
            v.label = label !== "" ? label : id
        }
        next.version = 1
        return next
    }

    function clone(v) { return JSON.parse(JSON.stringify(v)) }

    function computePreviewSplit(list) {
        const src = Array.isArray(list) ? list : []
        const left = []
        const pinned = []
        const right = []
        let seenPin = false
        let hasPin = false
        for (let i = 0; i < src.length; ++i) {
            const it = src[i]
            if (!it) continue
            if (it.pin === "center" && it.type !== "separator" && it.type !== "spacer") {
                hasPin = true
                seenPin = true
                pinned.push(it)
                continue
            }
            if (seenPin) right.push(it)
            else left.push(it)
        }
        return { left: left, pinned: pinned, right: right, hasPinned: hasPin }
    }

    function itemIndexById(id) {
        const arr = root.curItems
        for (let i = 0; i < arr.length; ++i)
            if (arr[i] && arr[i].id === id) return i
        return -1
    }

    function syncRename() {
        if (renameField) renameField.text = root.curVariant
            ? String(root.curVariant.label || "") : ""
    }

    function touch(next) {
        root.draft = next
        root.dirty = true
        root.errorText = ""
        // Reflect every drag/drop, add/remove and style change on the real bar
        // immediately, while keeping the file untouched until Apply.
        BarConfig.setPreview(next)
    }

    function updateVariant(fn) {
        if (!root.draft || !root.selectedVariant
                || !root.variants[root.selectedVariant]) return
        const next = root.clone(root.draft)
        fn(next.variants[root.selectedVariant])
        root.touch(next)
    }

    function selectVariant(id) {
        if (!id || !root.variants[id] || root.selectedVariant === id) return
        root.selectedVariant = id
        root.selectedItemId = ""
        root.cancelDrag()
        root.errorText = ""
        root.syncRename()
    }

    function addVariant() {
        if (!root.draft) return
        const next = root.clone(root.draft)
        let n = 2
        let key = "variant"
        while (next.variants[key]) {
            key = "variant-" + n
            ++n
        }
        const src = root.curVariant
        const label = "Variant " + (Object.keys(next.variants).length + 1)
        next.variants[key] = src
            ? root.clone(src)
            : { label: label, style: BarConfig.defaultStyle(), items: [] }
        next.variants[key].label = label
        root.touch(next)
        root.selectedVariant = key
        root.selectedItemId = ""
        root.syncRename()
    }

    function deleteVariant(id) {
        if (!root.draft || !root.variants[id]) return
        if (root.variantKeys.length <= 1) {
            root.errorText = "Keep at least one variant."
            return
        }
        const next = root.clone(root.draft)
        delete next.variants[id]
        const keys = Object.keys(next.variants)
        if (!next.variants[next.active]) {
            next.active = next.variants.main ? "main" : keys[0]
        }
        if (root.selectedVariant === id || !next.variants[root.selectedVariant])
            root.selectedVariant = next.active || keys[0]
        root.touch(next)
        root.selectedItemId = ""
        root.syncRename()
    }

    function useVariant(id) {
        if (!root.draft || !root.variants[id] || root.draft.active === id) return
        const next = root.clone(root.draft)
        next.active = id
        root.touch(next)
    }

    function setVariantLabel(text) {
        const value = String(text || "").trim()
        const finalLabel = value !== "" ? value : root.selectedVariant
        root.updateVariant(function(v) { v.label = finalLabel })
        if (renameField) renameField.text = finalLabel
    }

    function setStyle(key, value) {
        root.updateVariant(function(v) {
            if (!v.style) v.style = BarConfig.defaultStyle()
            v.style[key] = value
        })
    }

    // ── items ──────────────────────────────────────────────────────────
    function selectItem(id) {
        if (root.selectedItemId !== id) root.selectedItemId = id || ""
    }

    function addItem(type, at) {
        if (!root.curVariant || !WidgetRegistry.isValidType(type)) return
        const next = root.clone(root.draft)
        const v = next.variants[root.selectedVariant]
        const used = ({})
        for (let i = 0; i < v.items.length; ++i) used[v.items[i].id] = true
        const base = type === "separator" ? "sep" : (type === "spacer" ? "spacer" : type)
        let id = base
        let n = 2
        while (used[id]) {
            id = base + "-" + n
            ++n
        }
        const item = type === "spacer"
            ? { id: id, type: type, flex: 1 }
            : { id: id, type: type }
        const pos = Math.max(0, Math.min(v.items.length,
            at === undefined ? v.items.length : Math.round(at)))
        v.items.splice(pos, 0, item)
        root.touch(next)
        root.selectedItemId = id
    }

    function removeItem(id) {
        if (!root.curVariant) return
        const next = root.clone(root.draft)
        const arr = next.variants[root.selectedVariant].items
        const at = arr.findIndex(it => it.id === id)
        if (at < 0) return
        arr.splice(at, 1)
        root.touch(next)
        if (root.selectedItemId === id) root.selectedItemId = ""
    }

    function reorderItem(from, insertAt) {
        const arr0 = root.curItems
        if (from < 0 || from >= arr0.length) return
        let to = insertAt
        if (to > from) to -= 1
        to = Math.max(0, Math.min(arr0.length - 1, to))
        if (to === from) return
        const next = root.clone(root.draft)
        const arr = next.variants[root.selectedVariant].items
        const moved = arr.splice(from, 1)[0]
        arr.splice(to, 0, moved)
        root.touch(next)
    }

    function updateItem(id, fn) {
        if (!root.curVariant) return
        const next = root.clone(root.draft)
        const arr = next.variants[root.selectedVariant].items
        const it = arr.find(x => x.id === id)
        if (!it) return
        fn(it)
        root.touch(next)
    }

    function nudgeSelected(dir) {
        const idx = root.selectedIndex
        if (idx < 0) return
        if (dir < 0 && idx > 0) root.reorderItem(idx, idx - 1)
        else if (dir > 0 && idx < root.curItems.length - 1)
            root.reorderItem(idx, idx + 2)
    }

    // ── drag and drop ──────────────────────────────────────────────────
    function registerChip(id, chip) {
        if (!id || !chip) return
        root.chipRefs[id] = chip
    }

    function unregisterChip(id, chip) {
        if (id && root.chipRefs[id] === chip) delete root.chipRefs[id]
    }

    function resetDrag() {
        root.dragActive = false
        root.dragKind = ""
        root.dragFrom = -1
        root.dragType = ""
        root.dropValid = false
        root.overTrash = false
        root.dropIndex = -1
        root.indicatorX = 0
    }

    function cancelDrag() { root.resetDrag() }

    function beginDrag(kind, from, type, gx, gy) {
        root.dragActive = true
        root.dragKind = kind
        root.dragFrom = from
        root.dragType = type
        root.dragX = gx
        root.dragY = gy
        root.dropValid = false
        root.overTrash = false
        root.dropIndex = -1
        root.indicatorX = 0
    }

    function updateDragAt(gx, gy) {
        root.dragX = gx
        root.dragY = gy
        if (!root.dragActive) return

        if (root.dragKind === "item" && trashPill.visible) {
            const tp = trashPill.mapToItem(overlay, 0, 0)
            const hot = gx >= tp.x - 8 && gx <= tp.x + trashPill.width + 8
                && gy >= tp.y - 8 && gy <= tp.y + trashPill.height + 8
            if (hot) {
                root.overTrash = true
                root.dropValid = false
                root.dropIndex = -1
                return
            }
        }
        root.overTrash = false

        const sp = previewStrip.mapToItem(overlay, 0, 0)
        const inside = gx >= sp.x - 12 && gx <= sp.x + previewStrip.width + 12
            && gy >= sp.y - 20 && gy <= sp.y + previewStrip.height + 20
        if (!inside) {
            root.dropValid = false
            root.dropIndex = -1
            return
        }

        const arr = root.curItems
        let idx = arr.length
        for (let i = 0; i < arr.length; ++i) {
            const ch = root.chipRefs[arr[i].id]
            if (!ch) continue
            const pc = ch.mapToItem(overlay, ch.width / 2, 0)
            if (gx < pc.x) {
                idx = i
                break
            }
        }
        root.dropIndex = idx
        root.dropValid = true
        let ix = sp.x + 10
        if (arr.length > 0) {
            if (idx < arr.length) {
                const ch = root.chipRefs[arr[idx].id]
                if (ch) ix = ch.mapToItem(overlay, 0, 0).x - 3
            } else {
                const ch = root.chipRefs[arr[arr.length - 1].id]
                if (ch) ix = ch.mapToItem(overlay, ch.width, 0).x + 3
            }
        }
        root.indicatorX = Math.max(sp.x, Math.min(sp.x + previewStrip.width - 3, ix))
        root.indicatorY = sp.y + 2
        root.indicatorH = previewStrip.height - 4
    }

    function endDrag() {
        if (!root.dragActive) return
        const kind = root.dragKind
        const from = root.dragFrom
        const type = root.dragType
        const valid = root.dropValid
        const idx = root.dropIndex
        const trash = root.overTrash
        root.resetDrag()

        if (trash && kind === "item") {
            const it = root.curItems[from]
            if (it) root.removeItem(it.id)
            return
        }
        if (!valid) return
        if (kind === "item") {
            const it = root.curItems[from]
            if (!it) return
            root.reorderItem(from, idx)
            root.selectedItemId = it.id
        } else if (kind === "palette") {
            root.addItem(type, idx)
        }
    }

    Shortcut { sequence: "Escape"; onActivated: root.cancel() }
    Shortcut { sequence: "Ctrl+Return"; onActivated: root.applyDraft() }
    Shortcut { sequence: "Ctrl+S"; onActivated: root.applyDraft() }

    Component.onCompleted: root.syncRename()
    onSelectedVariantChanged: root.syncRename()

    Item {
        id: overlay

        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: OverlayPrefs.enabled ? life.progress : 0
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.cancel()
        }

        Rectangle {
            id: card

            readonly property real maxW: Math.max(520, overlay.width - 56)
            readonly property real maxH: Math.max(420, overlay.height - ShellLayout.windowTop - 30)

            width: Math.min(1820, card.maxW)
            height: Math.min(card.maxH, Math.max(460,
                18 * 2 + 44 + 24
                + (root.errorText !== "" ? 34 + 12 : 0)
                + bodyCol.implicitHeight))
            x: Math.round((overlay.width - width) / 2)
            y: Math.min(overlay.height - height - 14, ShellLayout.windowTop + 30)
            radius: 16
            color: Theme.bg
            border.width: 1
            border.color: Theme.line
            clip: true
            opacity: Math.min(1, life.progress * 1.7)
            scale: 0.97 + 0.03 * life.progress
            transformOrigin: Item.Center

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // ── header ─────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    spacing: 10

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 10
                        color: Theme.alpha(Theme.accent, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.42)
                        Text {
                            anchors.centerIn: parent
                            text: "󰀻"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 16
                        }
                    }

                    Column {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Row {
                            spacing: 8

                            Text {
                                text: "Bar editor"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Rectangle {
                                visible: root.curVariant !== null
                                height: 20
                                radius: 7
                                width: variantBadge.implicitWidth + 14
                                color: Theme.alpha(Theme.teal, 0.12)
                                border.width: 1
                                border.color: Theme.alpha(Theme.teal, 0.35)
                                Text {
                                    id: variantBadge
                                    anchors.centerIn: parent
                                    text: root.curVariant ? String(root.curVariant.label || root.selectedVariant) : ""
                                    color: Theme.teal
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }
                        Text {
                            text: "Drag items to arrange · bar previews live · Apply saves changes"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.dirty
                        text: "● Live preview · unsaved"
                        color: Theme.yellow
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // Cancel
                    Rectangle {
                        Layout.preferredWidth: cancelRow.implicitWidth + 26
                        Layout.preferredHeight: 34
                        radius: 10
                        color: cancelMouse.containsMouse
                            ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.045)
                        border.width: 1
                        border.color: cancelMouse.containsMouse ? Theme.alpha(Theme.fg, 0.32) : Theme.line

                        Row {
                            id: cancelRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "󰅖"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                            Text {
                                text: "Cancel"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cancel()
                        }
                    }

                    // Apply
                    Rectangle {
                        Layout.preferredWidth: applyRow.implicitWidth + 30
                        Layout.preferredHeight: 34
                        radius: 10
                        color: applyMouse.containsMouse
                            ? Theme.mix(Theme.accent, Theme.fg, 0.16) : Theme.accent
                        border.width: 1
                        border.color: Theme.accent

                        Row {
                            id: applyRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "󰄬"
                                color: Theme.on
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                            Text {
                                text: "Apply"
                                color: Theme.on
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: applyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyDraft()
                        }
                    }
                }

                // ── error banner ───────────────────────────────────────
                Rectangle {
                    visible: root.errorText !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? 34 : 0
                    radius: 9
                    color: Theme.alpha(Theme.red, 0.12)
                    border.width: 1
                    border.color: Theme.alpha(Theme.red, 0.45)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6
                        Text {
                            text: "󰅚"
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.errorText
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                // ── scrollable body ────────────────────────────────────
                Flickable {
                    id: bodyFlick

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: bodyCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: bodyCol.implicitHeight > height

                    Column {
                        id: bodyCol

                        width: bodyFlick.width
                        spacing: 12

                        // ── preview / order strip ──────────────────────
                        Rectangle {
                            width: parent.width
                            height: previewCol.implicitHeight + 22
                            radius: 13
                            color: Theme.alpha(Theme.fg, 0.028)
                            border.width: 1
                            border.color: Theme.line

                            Column {
                                id: previewCol

                                x: 14
                                y: 11
                                width: parent.width - 28
                                spacing: 8

                                RowLayout {
                                    width: parent.width
                                    height: 24
                                    spacing: 8

                                    Text {
                                        text: "PREVIEW"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.bold: true
                                        font.letterSpacing: 1.4
                                    }
                                    Text {
                                        text: "drag to reorder · ◎ = centred · drop from Add items below"
                                        color: Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: root.previewOverflow
                                        text: root.previewHasPinned
                                            ? "Too wide — preview scaled to fit"
                                            : "Too wide — scroll the strip"
                                        color: Theme.yellow
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                        font.bold: true
                                    }

                                    Rectangle {
                                        id: trashPill

                                        visible: root.dragActive && root.dragKind === "item"
                                        width: 92
                                        height: 24
                                        radius: 7
                                        color: root.overTrash
                                            ? Theme.alpha(Theme.red, 0.32)
                                            : Theme.alpha(Theme.fg, 0.055)
                                        border.width: 1
                                        border.color: root.overTrash ? Theme.red : Theme.line

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Text {
                                                text: "×"
                                                color: root.overTrash ? Theme.red : Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                            Text {
                                                text: root.overTrash ? "Release" : "Remove"
                                                color: root.overTrash ? Theme.red : Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: root.overTrash
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: previewBand

                                    width: parent.width
                                    height: previewStrip.height + 18
                                    radius: 10
                                    color: Theme.bg
                                    border.width: 1
                                    border.color: Theme.line
                                    clip: true

                                    // subtle centre guideline while a pin is active
                                    Rectangle {
                                        visible: root.previewHasPinned
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 5
                                        anchors.bottomMargin: 5
                                        width: 1
                                        color: Theme.alpha(Theme.accent, 0.22)
                                    }

                                    Flickable {
                                        id: previewStrip

                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: root.previewEdgeInset
                                        anchors.rightMargin: root.previewEdgeInset
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: Math.max(28, Math.min(68,
                                            Number(root.curStyle.height || 42)))
                                        contentWidth: root.previewHasPinned
                                            ? previewStrip.width : stripRow.width
                                        contentHeight: height
                                        interactive: false
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        WheelHandler {
                                            onWheel: (event) => {
                                                const maxX = Math.max(0,
                                                    previewStrip.contentWidth - previewStrip.width)
                                                previewStrip.contentX = Math.max(0, Math.min(maxX,
                                                    previewStrip.contentX - event.angleDelta.y * 0.6))
                                                event.accepted = true
                                            }
                                        }

                                        Item {
                                            id: stripHost

                                            width: previewStrip.contentWidth
                                            height: previewStrip.height

                                            // ── unpinned flow (left-packed, flex spacers) ──
                                            RowLayout {
                                                id: stripRow

                                                visible: !root.previewHasPinned
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: previewStrip.height
                                                width: Math.max(
                                                    root.hasFlexSpacer || root.curItems.length === 0
                                                        ? previewStrip.width : 0,
                                                    implicitWidth)
                                                spacing: root.previewSpacing

                                                Repeater {
                                                    model: root.previewFlow

                                                    delegate: BarEditorChip {
                                                        required property var modelData

                                                        editor: root
                                                        itemData: modelData
                                                        itemIndex: root.itemIndexById(modelData.id)
                                                        barHeight: stripRow.height
                                                        selected: root.selectedItemId === modelData.id
                                                    }
                                                }
                                            }

                                            // ── pinned layout: left · centre · right ──
                                            Item {
                                                id: pinnedStrip

                                                visible: root.previewHasPinned
                                                anchors.fill: parent

                                                RowLayout {
                                                    id: leftRow

                                                    visible: root.previewLeft.length > 0
                                                    anchors.left: parent.left
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: implicitWidth
                                                    height: implicitHeight
                                                    spacing: root.previewSpacing
                                                    scale: root.previewSideScale
                                                    transformOrigin: Item.Left

                                                    Repeater {
                                                        model: root.previewHasPinned
                                                            ? root.previewLeft : root.emptyItems

                                                        delegate: BarEditorChip {
                                                            required property var modelData

                                                            editor: root
                                                            itemData: modelData
                                                            itemIndex: root.itemIndexById(modelData.id)
                                                            barHeight: previewStrip.height
                                                            selected: root.selectedItemId === modelData.id
                                                        }
                                                    }
                                                }

                                                RowLayout {
                                                    id: centerRow

                                                    visible: root.previewPinned.length > 0
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: implicitWidth
                                                    height: implicitHeight
                                                    spacing: root.previewSpacing

                                                    Repeater {
                                                        model: root.previewHasPinned
                                                            ? root.previewPinned : root.emptyItems

                                                        delegate: BarEditorChip {
                                                            required property var modelData

                                                            editor: root
                                                            itemData: modelData
                                                            itemIndex: root.itemIndexById(modelData.id)
                                                            barHeight: previewStrip.height
                                                            selected: root.selectedItemId === modelData.id
                                                        }
                                                    }
                                                }

                                                RowLayout {
                                                    id: rightRow

                                                    visible: root.previewRight.length > 0
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: implicitWidth
                                                    height: implicitHeight
                                                    spacing: root.previewSpacing
                                                    scale: root.previewSideScale
                                                    transformOrigin: Item.Right

                                                    Repeater {
                                                        model: root.previewHasPinned
                                                            ? root.previewRight : root.emptyItems

                                                        delegate: BarEditorChip {
                                                            required property var modelData

                                                            editor: root
                                                            itemData: modelData
                                                            itemIndex: root.itemIndexById(modelData.id)
                                                            barHeight: previewStrip.height
                                                            selected: root.selectedItemId === modelData.id
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            visible: root.curItems.length === 0
                                            x: Math.round((previewStrip.width - implicitWidth) / 2)
                                            y: Math.round((previewStrip.height - height) / 2)
                                            text: "Empty strip — drag a widget here or click Add items"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                        }

                                    }
                                }

                                RowLayout {
                                    width: parent.width
                                    height: 16
                                    spacing: 10
                                    Text {
                                        text: (root.curVariant && root.curVariant.items ? root.curVariant.items.length : 0)
                                            + " items"
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: "height " + Number(root.curStyle.height || 42) + "px"
                                        color: Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: "spacing " + Number(root.curStyle.spacing || 0) + "px"
                                        color: Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: "panels r" + Number(root.curStyle.panelRadius || 0) + "px"
                                        color: Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: "pin ◎ keeps an item at the true screen centre"
                                        color: Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }

                        // ── body: left config · right add + inspector ──
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            Column {
                                Layout.preferredWidth: 320
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                // variants
                                Rectangle {
                                    width: parent.width
                                    height: variantCol.implicitHeight + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: variantCol

                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 7

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            Text {
                                                text: "VARIANTS"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: root.variantKeys.length
                                                    + (root.variantKeys.length === 1 ? " style" : " styles")
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        Repeater {
                                            model: root.variantKeys

                                            delegate: Rectangle {
                                                id: varRow

                                                required property int index
                                                required property string modelData

                                                readonly property string vid: varRow.modelData
                                                readonly property var vdata: root.variants[varRow.vid] || ({})
                                                readonly property bool selected: root.selectedVariant === varRow.vid
                                                readonly property bool isActive: root.draft && root.draft.active === varRow.vid

                                                width: variantCol.width
                                                height: 44
                                                radius: 10
                                                color: varRow.selected
                                                    ? Theme.alpha(Theme.accent, 0.14)
                                                    : (varMouse.containsMouse
                                                        ? Theme.alpha(Theme.fg, 0.075)
                                                        : Theme.alpha(Theme.fg, 0.03))
                                                border.width: 1
                                                border.color: varRow.selected
                                                    ? Theme.accent
                                                    : (varMouse.containsMouse
                                                        ? Theme.alpha(Theme.fg, 0.25) : Theme.line)

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 9
                                                    anchors.rightMargin: 6
                                                    spacing: 7

                                                    Text {
                                                        text: varRow.isActive ? "●" : "○"
                                                        color: varRow.isActive ? Theme.teal : Theme.dim
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                    }

                                                    Column {
                                                        Layout.fillWidth: true
                                                        Layout.alignment: Qt.AlignVCenter
                                                        spacing: 1
                                                        Text {
                                                            width: parent.width
                                                            text: String(varRow.vdata.label || varRow.vid)
                                                            color: varRow.selected ? Theme.accent : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 11
                                                            font.bold: varRow.selected || varRow.isActive
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            text: varRow.isActive
                                                                ? "Active on bar"
                                                                : (varRow.vdata.items ? varRow.vdata.items.length : 0)
                                                                    + " items"
                                                            color: varRow.isActive ? Theme.teal : Theme.dim
                                                            font.family: Theme.font
                                                            font.pixelSize: 8
                                                        }
                                                    }

                                                    // Use on bar
                                                    Rectangle {
                                                        visible: !varRow.isActive
                                                        width: 34
                                                        height: 22
                                                        radius: 6
                                                        color: useMouse.containsMouse
                                                            ? Theme.alpha(Theme.teal, 0.25)
                                                            : Theme.alpha(Theme.teal, 0.10)
                                                        border.width: 1
                                                        border.color: Theme.alpha(Theme.teal, 0.4)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "Use"
                                                            color: Theme.teal
                                                            font.family: Theme.font
                                                            font.pixelSize: 8
                                                            font.bold: true
                                                        }
                                                        MouseArea {
                                                            id: useMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.useVariant(varRow.vid)
                                                        }
                                                    }

                                                    // Delete
                                                    Rectangle {
                                                        visible: root.variantKeys.length > 1
                                                        width: 22
                                                        height: 22
                                                        radius: 6
                                                        color: delMouse.containsMouse
                                                            ? Theme.alpha(Theme.red, 0.22)
                                                            : "transparent"
                                                        border.width: delMouse.containsMouse ? 1 : 0
                                                        border.color: Theme.alpha(Theme.red, 0.45)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "×"
                                                            color: delMouse.containsMouse ? Theme.red : Theme.dim
                                                            font.family: Theme.font
                                                            font.pixelSize: 13
                                                            font.bold: true
                                                        }
                                                        MouseArea {
                                                            id: delMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.deleteVariant(varRow.vid)
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: varMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    z: -1
                                                    onClicked: root.selectVariant(varRow.vid)
                                                }
                                            }
                                        }

                                        // New variant + rename
                                        RowLayout {
                                            width: parent.width
                                            spacing: 6

                                            Rectangle {
                                                Layout.preferredWidth: 104
                                                Layout.preferredHeight: 30
                                                radius: 8
                                                color: newMouse.containsMouse
                                                    ? Theme.alpha(Theme.accent, 0.20)
                                                    : Theme.alpha(Theme.fg, 0.04)
                                                border.width: 1
                                                border.color: newMouse.containsMouse
                                                    ? Theme.accent : Theme.line
                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Text {
                                                        text: "+"
                                                        color: Theme.accent
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                        font.bold: true
                                                    }
                                                    Text {
                                                        text: "New variant"
                                                        color: Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                    }
                                                }
                                                MouseArea {
                                                    id: newMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.addVariant()
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: 8
                                                color: Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: renameField.activeFocus
                                                    ? Theme.accent : Theme.line
                                                TextInput {
                                                    id: renameField
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 9
                                                    anchors.rightMargin: 9
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                    selectByMouse: true
                                                    clip: true
                                                    onEditingFinished: root.setVariantLabel(text)
                                                }
                                            }
                                        }
                                    }
                                }

                                // style controls
                                Rectangle {
                                    width: parent.width
                                    height: styleCol.implicitHeight + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: styleCol

                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 4

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            Text {
                                                text: "STYLE"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "live preview above"
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        SliderRow {
                                            width: parent.width
                                            label: "Height"
                                            value: Number(root.curStyle.height || 42)
                                            valueText: Math.round(value) + " px"
                                            min: 24; max: 96; step: 1
                                            onEdited: (v) => root.setStyle("height", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Edge inset"
                                            value: Number(root.curStyle.edgeInset || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 120; step: 1
                                            onEdited: (v) => root.setStyle("edgeInset", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Item spacing"
                                            value: Number(root.curStyle.spacing || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 24; step: 1
                                            onEdited: (v) => root.setStyle("spacing", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Section gap"
                                            value: Number(root.curStyle.sectionGap || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 32; step: 1
                                            onEdited: (v) => root.setStyle("sectionGap", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Panel radius"
                                            value: Number(root.curStyle.panelRadius || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 52; step: 1
                                            onEdited: (v) => root.setStyle("panelRadius", Math.round(v))
                                        }
                                    }
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                // palette
                                Rectangle {
                                    width: parent.width
                                    height: paletteCol.implicitHeight + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: paletteCol

                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 8

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            Text {
                                                text: "ADD ITEMS"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "click to add at the end · drag onto the strip"
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        Grid {
                                            id: paletteGrid

                                            width: parent.width
                                            columns: 4
                                            columnSpacing: 6
                                            rowSpacing: 6

                                            Repeater {
                                                model: WidgetRegistry.palette()

                                                delegate: Rectangle {
                                                    id: palTile

                                                    required property var modelData

                                                    readonly property int typeCount: {
                                                        let n = 0
                                                        const arr = root.curItems
                                                        for (let i = 0; i < arr.length; ++i)
                                                            if (arr[i].type === palTile.modelData.type) ++n
                                                        return n
                                                    }

                                                    width: (paletteGrid.width - 18) / 4
                                                    height: 32
                                                    radius: 9
                                                    color: palMouse.pressed
                                                        ? Theme.alpha(Theme.accent, 0.26)
                                                        : (palMouse.containsMouse
                                                            ? Theme.alpha(Theme.accent, 0.16)
                                                            : Theme.alpha(Theme.fg, 0.035))
                                                    border.width: 1
                                                    border.color: palMouse.containsMouse
                                                        ? Theme.accent : Theme.line

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 8
                                                        anchors.rightMargin: 7
                                                        spacing: 5

                                                        Text {
                                                            text: palTile.modelData.icon || "?"
                                                            color: palMouse.containsMouse
                                                                ? Theme.accent : Theme.fg
                                                            opacity: 0.9
                                                            font.family: Theme.font
                                                            font.pixelSize: 10
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: palTile.modelData.label
                                                            color: palMouse.containsMouse
                                                                ? Theme.fg : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: palMouse.containsMouse
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            visible: palTile.typeCount > 0
                                                            text: String(palTile.typeCount)
                                                            color: Theme.dim
                                                            font.family: Theme.font
                                                            font.pixelSize: 8
                                                        }
                                                        Text {
                                                            text: "+"
                                                            color: palMouse.containsMouse
                                                                ? Theme.accent : Theme.muted
                                                            font.family: Theme.font
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: palMouse

                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        acceptedButtons: Qt.LeftButton
                                                        cursorShape: Qt.PointingHandCursor
                                                        preventStealing: true

                                                        property real pressX: 0
                                                        property real pressY: 0
                                                        property bool mayDrag: false

                                                        onPressed: (mouse) => {
                                                            pressX = mouse.x
                                                            pressY = mouse.y
                                                            mayDrag = true
                                                        }
                                                        onPositionChanged: (mouse) => {
                                                            if (!pressed) return
                                                            if (!mayDrag) {
                                                                if (root.dragActive
                                                                        && root.dragKind === "palette"
                                                                        && root.dragType === palTile.modelData.type) {
                                                                    const p = palMouse.mapToItem(overlay, mouse.x, mouse.y)
                                                                    root.updateDragAt(p.x, p.y)
                                                                }
                                                                return
                                                            }
                                                            if (Math.abs(mouse.x - pressX) > 4
                                                                    || Math.abs(mouse.y - pressY) > 4) {
                                                                mayDrag = false
                                                                const p = palMouse.mapToItem(overlay, mouse.x, mouse.y)
                                                                root.beginDrag("palette", -1,
                                                                    palTile.modelData.type, p.x, p.y)
                                                                root.updateDragAt(p.x, p.y)
                                                            }
                                                        }
                                                        onReleased: (mouse) => {
                                                            if (!mayDrag && root.dragActive
                                                                    && root.dragKind === "palette"
                                                                    && root.dragType === palTile.modelData.type) {
                                                                const p = palMouse.mapToItem(overlay, mouse.x, mouse.y)
                                                                root.updateDragAt(p.x, p.y)
                                                                root.endDrag()
                                                            } else if (mayDrag) {
                                                                root.addItem(palTile.modelData.type)
                                                            }
                                                            mayDrag = false
                                                        }
                                                        onCanceled: {
                                                            mayDrag = false
                                                            if (root.dragActive) root.cancelDrag()
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // selected item inspector
                                Rectangle {
                                    width: parent.width
                                    height: (root.selectedItem ? inspectorCol.implicitHeight
                                        : emptyInspector.implicitHeight) + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: emptyInspector

                                        visible: root.selectedItem === null
                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 7

                                        Text {
                                            text: "ITEM INSPECTOR"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 1.4
                                        }
                                        Text {
                                            width: parent.width
                                            text: "Click an item on the strip to pin it to the centre, hide it, resize a spacer, move it, or remove it."
                                            color: Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            wrapMode: Text.WordWrap
                                            lineHeight: 1.25
                                        }
                                    }

                                    Column {
                                        id: inspectorCol

                                        visible: root.selectedItem !== null
                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 9

                                        RowLayout {
                                            width: parent.width
                                            height: 26
                                            spacing: 7

                                            Text {
                                                text: root.selectedMeta ? (root.selectedMeta.icon || "?") : "?"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 13
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: root.selectedMeta
                                                    ? root.selectedMeta.label
                                                    : (root.selectedItem ? root.selectedItem.type : "")
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: root.selectedItem
                                                    ? root.selectedItem.type + " · id " + root.selectedItem.id
                                                    : ""
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 8
                                                elide: Text.ElideRight
                                            }
                                            // remove
                                            Rectangle {
                                                width: 72
                                                height: 26
                                                radius: 7
                                                color: rmMouse.containsMouse
                                                    ? Theme.alpha(Theme.red, 0.24)
                                                    : Theme.alpha(Theme.red, 0.08)
                                                border.width: 1
                                                border.color: rmMouse.containsMouse
                                                    ? Theme.red : Theme.alpha(Theme.red, 0.35)
                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Text {
                                                        text: "×"
                                                        color: Theme.red
                                                        font.family: Theme.font
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                    }
                                                    Text {
                                                        text: "Remove"
                                                        color: Theme.red
                                                        font.family: Theme.font
                                                        font.pixelSize: 8
                                                        font.bold: true
                                                    }
                                                }
                                                MouseArea {
                                                    id: rmMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.selectedItem)
                                                            root.removeItem(root.selectedItem.id)
                                                    }
                                                }
                                            }
                                        }

                                        // widget options
                                        RowLayout {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.type !== "separator"
                                                && root.selectedItem.type !== "spacer"
                                            width: parent.width
                                            spacing: 7

                                            Rectangle {
                                                id: pinChip

                                                readonly property bool on: root.selectedItem
                                                    && root.selectedItem.pin === "center"
                                                readonly property bool hot: pinMouse.containsMouse
                                                width: pinRow.implicitWidth + 20
                                                height: 28
                                                radius: 8
                                                color: pinChip.on
                                                    ? Theme.alpha(Theme.accent, 0.18)
                                                    : (pinChip.hot
                                                        ? Theme.alpha(Theme.fg, 0.09)
                                                        : Theme.alpha(Theme.fg, 0.035))
                                                border.width: 1
                                                border.color: pinChip.on ? Theme.accent : Theme.line
                                                Row {
                                                    id: pinRow
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Text {
                                                        text: pinChip.on ? "◎" : "○"
                                                        color: pinChip.on ? Theme.accent : Theme.muted
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                    }
                                                    Text {
                                                        text: "Centre pin"
                                                        color: pinChip.on ? Theme.accent : Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: pinChip.on
                                                    }
                                                }
                                                MouseArea {
                                                    id: pinMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.selectedItem)
                                                            root.updateItem(root.selectedItem.id, function(it) {
                                                                if (it.pin === "center") delete it.pin
                                                                else it.pin = "center"
                                                            })
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                id: visChip

                                                readonly property bool on: !root.selectedItem
                                                    || root.selectedItem.visible !== false
                                                readonly property bool hot: visMouse.containsMouse
                                                width: visRow.implicitWidth + 20
                                                height: 28
                                                radius: 8
                                                color: visChip.on
                                                    ? Theme.alpha(Theme.teal, 0.15)
                                                    : Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: visChip.on
                                                    ? Theme.alpha(Theme.teal, 0.55) : Theme.line
                                                Row {
                                                    id: visRow
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Text {
                                                        text: visChip.on ? "●" : "○"
                                                        color: visChip.on ? Theme.teal : Theme.muted
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                    }
                                                    Text {
                                                        text: "Visible"
                                                        color: visChip.on ? Theme.teal : Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: visChip.on
                                                    }
                                                }
                                                MouseArea {
                                                    id: visMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.selectedItem)
                                                            root.updateItem(root.selectedItem.id, function(it) {
                                                                if (it.visible === false) delete it.visible
                                                                else it.visible = false
                                                            })
                                                    }
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            // move left/right
                                            Rectangle {
                                                width: 28
                                                height: 28
                                                radius: 8
                                                color: mlMouse.containsMouse
                                                    ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: Theme.line
                                                opacity: root.selectedIndex > 0 ? 1 : 0.4
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "←"
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 12
                                                }
                                                MouseArea {
                                                    id: mlMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.nudgeSelected(-1)
                                                }
                                            }
                                            Rectangle {
                                                width: 28
                                                height: 28
                                                radius: 8
                                                color: mrMouse.containsMouse
                                                    ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: Theme.line
                                                opacity: root.selectedIndex >= 0
                                                    && root.selectedIndex < root.curItems.length - 1 ? 1 : 0.4
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "→"
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 12
                                                }
                                                MouseArea {
                                                    id: mrMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.nudgeSelected(1)
                                                }
                                            }
                                        }

                                        Text {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.pin === "center"
                                            width: parent.width
                                            text: "Pinned items sit at the true screen centre; the remaining items flow to their left and right."
                                            color: Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            wrapMode: Text.WordWrap
                                        }

                                        // spacer options
                                        Column {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.type === "spacer"
                                            width: parent.width
                                            spacing: 7

                                            RowLayout {
                                                width: parent.width
                                                spacing: 7

                                                Rectangle {
                                                    id: flexChip

                                                    readonly property bool on: root.selectedItem
                                                        && root.selectedItem.flex !== undefined
                                                        && Number(root.selectedItem.flex) > 0
                                                    readonly property bool hot: flexMouse.containsMouse
                                                    width: flexRow.implicitWidth + 20
                                                    height: 28
                                                    radius: 8
                                                    color: flexChip.on
                                                        ? Theme.alpha(Theme.accent, 0.18)
                                                        : (flexChip.hot
                                                            ? Theme.alpha(Theme.fg, 0.09)
                                                            : Theme.alpha(Theme.fg, 0.035))
                                                    border.width: 1
                                                    border.color: flexChip.on ? Theme.accent : Theme.line
                                                    Row {
                                                        id: flexRow
                                                        anchors.centerIn: parent
                                                        spacing: 5
                                                        Text {
                                                            text: flexChip.on ? "●" : "○"
                                                            color: flexChip.on ? Theme.accent : Theme.muted
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                        }
                                                        Text {
                                                            text: "Flexible"
                                                            color: flexChip.on ? Theme.accent : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: flexChip.on
                                                        }
                                                    }
                                                    MouseArea {
                                                        id: flexMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (!root.selectedItem) return
                                                            root.updateItem(root.selectedItem.id, function(it) {
                                                                if (Number(it.flex) > 0) {
                                                                    it.width = 24
                                                                    delete it.flex
                                                                } else {
                                                                    it.flex = 1
                                                                    delete it.width
                                                                }
                                                            })
                                                        }
                                                    }
                                                }

                                                Text {
                                                    text: flexChip.on
                                                        ? "takes leftover space, weighted by the flex value"
                                                        : "fixed empty width"
                                                    color: Theme.dim
                                                    font.family: Theme.font
                                                    font.pixelSize: 9
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            SliderRow {
                                                visible: flexChip.on
                                                width: parent.width
                                                label: "Flex weight"
                                                value: root.selectedItem
                                                    ? Number(root.selectedItem.flex || 1) : 1
                                                valueText: Math.round(value) + "×"
                                                min: 1; max: 8; step: 1
                                                onEdited: (v) => {
                                                    if (root.selectedItem)
                                                        root.updateItem(root.selectedItem.id,
                                                            function(it) { it.flex = Math.round(v); delete it.width })
                                                }
                                            }
                                            SliderRow {
                                                visible: !flexChip.on
                                                width: parent.width
                                                label: "Fixed width"
                                                value: root.selectedItem
                                                    ? Number(root.selectedItem.width || 24) : 24
                                                valueText: Math.round(value) + " px"
                                                min: 1; max: 200; step: 1
                                                onEdited: (v) => {
                                                    if (root.selectedItem)
                                                        root.updateItem(root.selectedItem.id,
                                                            function(it) { it.width = Math.round(v); delete it.flex })
                                                }
                                            }
                                        }

                                        // separator hint
                                        Text {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.type === "separator"
                                            width: parent.width
                                            text: "A thin divider. Section gap adds extra margin around separators."
                                            color: Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // drop insertion indicator, kept in overlay coordinates so it
        // stays aligned even when the strip is scrolled horizontally
        Rectangle {
            visible: root.dragActive && root.dropValid
            z: 55
            x: root.indicatorX
            y: root.indicatorY
            width: 3
            height: root.indicatorH
            radius: 1.5
            color: Theme.accent
        }

        // floating drag proxy
        Rectangle {
            id: dragProxy

            visible: root.dragActive
            z: 100
            x: Math.round(root.dragX - width / 2)
            y: Math.round(root.dragY - height / 2)
            width: proxyRow.implicitWidth + 22
            height: 30
            radius: 9
            color: root.overTrash
                ? Theme.alpha(Theme.red, 0.35) : Theme.alpha(Theme.accent, 0.24)
            border.width: 1
            border.color: root.overTrash ? Theme.red : Theme.accent
            opacity: 0.94

            Row {
                id: proxyRow
                anchors.centerIn: parent
                spacing: 5

                readonly property var entry: WidgetRegistry.entry(root.dragType)

                Text {
                    text: proxyRow.entry ? (proxyRow.entry.icon || "?") : "?"
                    color: root.overTrash ? Theme.red : Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    text: proxyRow.entry ? proxyRow.entry.label : root.dragType
                    color: root.overTrash ? Theme.red : Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }
    }
}
