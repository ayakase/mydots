// BarConfig.qml — owns bar.json: the top bar's variants, style tokens and item
// ordering. The bar renderer, the Shell menu and the bar editor all read/write
// this model. Writes go through scripts/bar-config.py (atomic replace); a file
// watcher reloads hand edits and keeps the last valid config if the file is
// temporarily invalid.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string confDir: (Quickshell.env("XDG_CONFIG_HOME")
        || (Quickshell.env("HOME") + "/.config")) + "/quickshell/mydots"
    readonly property string barPath: root.confDir + "/bar.json"
    readonly property string scriptPath: Qt.resolvedUrl("../scripts/bar-config.py")
        .toString().replace("file://", "")

    property var config: root.defaultConfig()
    property bool ready: false
    property int generation: 0
    // True while the bar editor is open: widget hover/click actions are
    // suspended and the real bar is used as the drag-and-drop edit surface.
    property bool editing: false
    // Live editor preview: `config` reflects the draft on the bar, while the
    // last committed config stays in committedConfig and on disk. Cancel
    // restores it; Apply commits and writes it.
    property bool previewing: false
    property var committedConfig: null
    property bool saveQueued: false
    property bool reloadQueued: false
    property string lastError: ""

    // Stable item array for the active variant: only reassigned when the
    // item list's content actually changes, so style-only updates never
    // destroy/recreate the bar widgets and their polling processes.
    property var activeItems: root.defaultItems()
    property string _itemsKey: JSON.stringify(root.defaultItems())

    readonly property var activeVariant: {
        const c = root.config
        if (!c || !c.variants) return null
        if (c.variants[c.active]) return c.variants[c.active]
        const keys = Object.keys(c.variants)
        return keys.length ? c.variants[keys[0]] : null
    }

    readonly property string activeId: {
        const c = root.config
        if (c && c.variants && c.variants[c.active]) return c.active
        return ""
    }

    readonly property var activeStyle: {
        const v = root.activeVariant
        return root.normalizeStyle(v ? v.style : null)
    }

    readonly property int activeHeight: {
        const h = Number(root.activeStyle.height)
        return Math.max(24, Math.min(96, Math.round(isFinite(h) ? h : 42)))
    }

    readonly property var variantList: {
        const out = []
        const c = root.config
        if (!c || !c.variants) return out
        for (const id of Object.keys(c.variants)) {
            const v = c.variants[id]
            out.push({
                id: id,
                label: (v && v.label) ? String(v.label) : id,
                active: id === c.active
            })
        }
        return out
    }

    function clone(v) { return JSON.parse(JSON.stringify(v)) }

    function defaultStyle() {
        return {
            height: 42,
            edgeInset: 20,
            spacing: 6,
            sectionGap: 6,
            panelRadius: 28
        }
    }

    function defaultItems() {
        return [
            { id: "system", type: "specs" },
            { id: "sep-left", type: "separator" },
            { id: "network", type: "network" },
            { id: "opencode", type: "opencode" },
            { id: "workspaces", type: "workspaces", pin: "center" },
            { id: "power", type: "power" },
            { id: "caffeine", type: "caffeine" },
            { id: "media", type: "media" },
            { id: "sep-media", type: "separator" },
            { id: "notifications", type: "notifications" },
            { id: "clock", type: "clock" },
            { id: "sep-clock", type: "separator" },
            { id: "bluetooth", type: "bluetooth" },
            { id: "quick", type: "quick" },
            { id: "sep-quick", type: "separator" },
            { id: "ports", type: "ports" },
            { id: "privacy", type: "privacy" },
            { id: "tray", type: "tray" }
        ]
    }

    function defaultConfig() {
        return {
            version: 1,
            active: "main",
            variants: {
                main: {
                    label: "Main",
                    style: root.defaultStyle(),
                    items: root.defaultItems()
                }
            }
        }
    }

    function clampNumber(v, lo, hi, fallback) {
        const n = Number(v)
        if (!isFinite(n)) return fallback
        return Math.max(lo, Math.min(hi, n))
    }

    function normalizeStyle(raw) {
        const s = raw && typeof raw === "object" ? raw : {}
        const d = root.defaultStyle()
        return {
            height: Math.round(root.clampNumber(s.height, 24, 96, d.height)),
            edgeInset: Math.round(root.clampNumber(s.edgeInset, 0, 180, d.edgeInset)),
            spacing: Math.round(root.clampNumber(s.spacing, 0, 40, d.spacing)),
            sectionGap: Math.round(root.clampNumber(s.sectionGap, 0, 80, d.sectionGap)),
            panelRadius: Math.round(root.clampNumber(s.panelRadius, 0, 64, d.panelRadius))
        }
    }

    function normalizeItems(rawItems) {
        const out = []
        const used = ({})
        if (!Array.isArray(rawItems)) return out
        for (let i = 0; i < rawItems.length; ++i) {
            const raw = rawItems[i]
            if (!raw || typeof raw !== "object") continue
            const type = String(raw.type || "").trim()
            if (!WidgetRegistry.isValidType(type)) continue
            let base = String(raw.id || type).trim().replace(/[^A-Za-z0-9_-]/g, "-")
            if (base === "") base = type
            let id = base
            let n = 2
            while (used[id]) {
                id = base + "-" + n
                ++n
            }
            used[id] = true
            const item = { id: id, type: type }
            if (type === "spacer") {
                const w = Number(raw.width)
                if (isFinite(w) && w > 0) {
                    // fixed-width spacer; flex and width are mutually exclusive
                    item.width = Math.round(Math.max(1, Math.min(400, w)))
                } else {
                    const f = Number(raw.flex)
                    item.flex = isFinite(f)
                        ? Math.round(Math.max(1, Math.min(20, f)))
                        : 1
                }
            }
            if (raw.visible === false) item.visible = false
            if (raw.pin === "center" && type !== "separator" && type !== "spacer")
                item.pin = "center"
            if (raw.settings && typeof raw.settings === "object")
                item.settings = root.clone(raw.settings)
            out.push(item)
        }
        return out
    }

    function normalizeVariant(key, raw) {
        const src = raw && typeof raw === "object" ? raw : {}
        const label = String(src.label || key || "Variant").trim() || String(key || "Variant")
        return {
            label: label,
            style: root.normalizeStyle(src.style),
            items: root.normalizeItems(src.items)
        }
    }

    function normalizeConfig(raw) {
        if (!raw || typeof raw !== "object") return root.defaultConfig()
        const rawVariants = raw.variants && typeof raw.variants === "object"
            && !Array.isArray(raw.variants) ? raw.variants : null
        if (!rawVariants) return root.defaultConfig()
        const variants = {}
        const keys = Object.keys(rawVariants)
        for (let i = 0; i < keys.length; ++i) {
            const key = String(keys[i] || "").trim()
            if (!key) continue
            variants[key] = root.normalizeVariant(key, rawVariants[key])
        }
        const ids = Object.keys(variants)
        if (ids.length === 0) return root.defaultConfig()
        let active = String(raw.active || "")
        if (!variants[active]) active = variants.main ? "main" : ids[0]
        return { version: 1, active: active, variants: variants }
    }

    function syncDerived() {
        const v = root.activeVariant
        const items = v && Array.isArray(v.items) ? v.items : []
        const key = JSON.stringify(items)
        if (key !== root._itemsKey) {
            root._itemsKey = key
            root.activeItems = items
        }
    }

    function _install(next, allowPanelsReset) {
        const changed = JSON.stringify(next) !== JSON.stringify(root.config)
        if (!changed) return false
        if (allowPanelsReset && root.ready && typeof Panels !== "undefined")
            Panels.reset()
        root.config = next
        root.syncDerived()
        root.generation += 1
        return true
    }

    function loadFromText(text) {
        let parsed = null
        let valid = false
        try {
            parsed = JSON.parse(text || "{}")
            valid = parsed && typeof parsed === "object"
                && parsed.variants && typeof parsed.variants === "object"
                && !Array.isArray(parsed.variants)
                && Object.keys(parsed.variants).length > 0
        } catch (e) {
            valid = false
            parsed = null
        }
        const wasReady = root.ready
        if (!valid) {
            if (!wasReady) {
                root._install(root.defaultConfig(), false)
                root.ready = true
                root.syncDerived()
            }
            root.ready = true
            root.lastError = "bar.json is invalid; keeping the last good layout"
            return
        }
        root.lastError = ""
        root._install(root.normalizeConfig(parsed), wasReady)
        root.ready = true
        root.syncDerived()
    }

    function reload() {
        if (root.previewing) return
        if (loadProc.running) {
            root.reloadQueued = true
            return
        }
        loadProc.running = true
    }

    function applyConfig(next) {
        const normalized = root.normalizeConfig(next)
        const changed = JSON.stringify(normalized) !== JSON.stringify(root.config)
        root.previewing = false
        root.committedConfig = null
        root._install(normalized, true)
        if (changed) root.save()
        return normalized
    }

    // Apply a draft to the live bar without touching bar.json.
    function setPreview(next) {
        if (!root.previewing) {
            root.committedConfig = root.clone(root.config)
            root.previewing = true
        }
        const normalized = root.normalizeConfig(next)
        root._install(normalized, true)
        return normalized
    }

    function cancelPreview() {
        if (!root.previewing) return
        const back = root.committedConfig
        root.previewing = false
        root.committedConfig = null
        if (back) root._install(back, true)
    }

    function commitPreview(next) {
        const wasPreview = root.previewing
        root.previewing = false
        root.committedConfig = null
        const normalized = root.normalizeConfig(next)
        const changed = JSON.stringify(normalized) !== JSON.stringify(root.config)
        root._install(normalized, true)
        if (changed || wasPreview) root.save()
        return normalized
    }

    function setActive(id) {
        if (!root.config.variants || !root.config.variants[id]) return false
        if (root.config.active === id) return true
        const next = root.clone(root.config)
        next.active = id
        root.applyConfig(next)
        return true
    }

    function updateActiveStyle(key, value) {
        const id = root.activeId
        if (!id) return false
        const next = root.clone(root.config)
        if (!next.variants[id].style) next.variants[id].style = root.defaultStyle()
        next.variants[id].style[key] = value
        root.applyConfig(next)
        return true
    }

    function createVariantId(base) {
        const stem = String(base || "variant").trim().replace(/[^A-Za-z0-9_-]/g, "-") || "variant"
        const variants = root.config.variants || {}
        if (!variants[stem]) return stem
        let n = 2
        while (variants[stem + "-" + n]) ++n
        return stem + "-" + n
    }

    function save() {
        saveTimer.restart()
    }

    function flushSave() {
        if (saveProc.running) {
            root.saveQueued = true
            return
        }
        root.saveQueued = false
        saveProc.command = ["python3", root.scriptPath, "apply", JSON.stringify(root.config)]
        saveProc.running = true
    }

    property Timer saveTimer: Timer {
        interval: 90
        repeat: false
        onTriggered: root.flushSave()
    }

    property Process loadProc: Process {
        command: ["python3", root.scriptPath, "get"]
        stdout: StdioCollector {
            onStreamFinished: root.loadFromText(this.text)
        }
        onExited: (exitCode, exitStatus) => {
            if (!root.ready) root.loadFromText("{}")
            if (root.reloadQueued) {
                root.reloadQueued = false
                Qt.callLater(root.reload)
            }
        }
    }

    property Process saveProc: Process {
        command: []
        onExited: (exitCode, exitStatus) => {
            if (root.saveQueued) root.flushSave()
        }
    }

    // Reload hand edits to bar.json. Our own saves produce an identical
    // normalized config, so the reload is a no-op.
    property FileView watcher: FileView {
        path: root.barPath
        watchChanges: true
        onFileChanged: root.reload()
    }

    Component.onCompleted: loadProc.running = true
}
