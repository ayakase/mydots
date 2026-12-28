// BarEdit.qml — state and edit operations for the in-place top bar editor.
// The real bar stays visible and becomes the drag-and-drop surface; this
// singleton owns the draft config, selection, drag state and live preview.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

QtObject {
    id: root

    property bool open: false
    property var draft: null
    property var originalDraft: null
    property string selectedVariant: ""
    property string selectedItemId: ""
    property bool dirty: false
    property string errorText: ""
    property string targetScreen: ""
    property var barOverflow: false

    // live scene hooks set by the bar / panel currently owning the edit UI
    property Item coordRoot: null
    property Item trashTarget: null
    property var itemRefs: ({})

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

    // ── lifecycle ──────────────────────────────────────────────────────
    function openEditor() {
        if (root.open) return
        const base = BarConfig.clone(BarConfig.config)
        root.originalDraft = root.clone(base)
        root.draft = base
        const active = base && base.variants && base.variants[base.active]
            ? base.active : (base && base.variants ? Object.keys(base.variants)[0] : "")
        root.selectedVariant = active || ""
        root.selectedItemId = ""
        root.errorText = ""
        root.dirty = false
        root.resetDrag()
        Panels.reset()
        root.targetScreen = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""
        BarConfig.editing = true
        root.open = true
    }

    function cancel() {
        if (!root.open) return
        root.resetDrag()
        BarConfig.cancelPreview()
        BarConfig.editing = false
        root.open = false
        root.selectedItemId = ""
        root.errorText = ""
    }

    function toggleEditor() {
        if (root.open) root.cancel()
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
        BarConfig.editing = false
        root.dirty = false
        root.resetDrag()
        root.open = false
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

    // Restore the layout positions (and all draft edits) from when the editor
    // was opened, while keeping edit mode active.
    function resetDraft() {
        if (!root.originalDraft) return
        root.resetDrag()
        root.draft = root.clone(root.originalDraft)
        const keys = Object.keys(root.draft.variants)
        root.selectedVariant = root.draft.variants[root.draft.active]
            ? root.draft.active : (keys.length ? keys[0] : "")
        root.selectedItemId = ""
        root.errorText = ""
        root.dirty = false
        BarConfig.cancelPreview()
    }

    function touch(next) {
        root.draft = next
        root.dirty = true
        root.errorText = ""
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
        if (!id || !root.variants[id]) return
        if (root.selectedVariant === id && root.draft.active === id) return
        const next = root.clone(root.draft)
        const activeChanged = next.active !== id
        next.active = id
        root.selectedVariant = id
        root.selectedItemId = ""
        root.cancelDrag()
        root.errorText = ""
        if (activeChanged) root.touch(next)
        else root.draft = next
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
        next.active = key
        root.selectedVariant = key
        root.touch(next)
        root.selectedItemId = ""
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
        if (!next.variants[next.active])
            next.active = next.variants.main ? "main" : keys[0]
        if (root.selectedVariant === id || !next.variants[root.selectedVariant])
            root.selectedVariant = next.active || keys[0]
        root.touch(next)
        root.selectedItemId = ""
    }

    function useVariant(id) {
        root.selectVariant(id)
    }

    function setVariantLabel(text) {
        const value = String(text || "").trim()
        const finalLabel = value !== "" ? value : root.selectedVariant
        root.updateVariant(function(v) { v.label = finalLabel })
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

    function itemIndexById(id) {
        const arr = root.curItems
        for (let i = 0; i < arr.length; ++i)
            if (arr[i] && arr[i].id === id) return i
        return -1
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

    // ── in-place bar item registry ─────────────────────────────────────
    function registerItem(id, item) {
        if (!id || !item) return
        root.itemRefs[id] = item
    }

    function unregisterItem(id, item) {
        if (id && root.itemRefs[id] === item) delete root.itemRefs[id]
    }

    // ── drag and drop ──────────────────────────────────────────────────
    function resetDrag() {
        root.dragActive = false
        root.dragKind = ""
        root.dragFrom = -1
        root.dragType = ""
        root.dropValid = false
        root.overTrash = false
        root.dropIndex = -1
        root.indicatorX = 0
        root.indicatorY = 0
        root.indicatorH = 0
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

        if (root.dragKind === "item" && root.trashTarget && root.coordRoot) {
            const tp = root.trashTarget.mapToItem(root.coordRoot, 0, 0)
            const hot = gx >= tp.x - 8 && gx <= tp.x + root.trashTarget.width + 8
                && gy >= tp.y - 8 && gy <= tp.y + root.trashTarget.height + 8
            if (hot) {
                root.overTrash = true
                root.dropValid = false
                root.dropIndex = -1
                return
            }
        }
        root.overTrash = false
        if (!root.coordRoot) {
            root.dropValid = false
            root.dropIndex = -1
            return
        }

        const barH = BarConfig.activeHeight
        const inside = gx >= 0 && gx <= root.coordRoot.width
            && gy >= -6 && gy <= barH + 10
        if (!inside) {
            root.dropValid = false
            root.dropIndex = -1
            return
        }

        const arr = root.curItems
        let idx = arr.length
        for (let i = 0; i < arr.length; ++i) {
            const ch = root.itemRefs[arr[i].id]
            if (!ch || !ch.visible) continue
            const pc = ch.mapToItem(root.coordRoot, ch.width / 2, 0)
            if (gx < pc.x) {
                idx = i
                break
            }
        }
        root.dropIndex = idx
        root.dropValid = true
        let ix = 10
        if (arr.length > 0) {
            if (idx < arr.length) {
                const ch = root.itemRefs[arr[idx].id]
                if (ch && ch.visible) ix = ch.mapToItem(root.coordRoot, 0, 0).x - 3
            } else {
                const ch = root.itemRefs[arr[arr.length - 1].id]
                if (ch && ch.visible) ix = ch.mapToItem(root.coordRoot, ch.width, 0).x + 3
            }
        }
        root.indicatorX = Math.max(3, Math.min(root.coordRoot.width - 3, ix))
        root.indicatorY = 2
        root.indicatorH = Math.max(8, barH - 4)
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
}
