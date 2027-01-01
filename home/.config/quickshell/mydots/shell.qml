// shell.qml — entry point. Two independent axes:
//   * palette (Colorway.qml + palettes/palettes.json) — colours only
//   * layout  (ShellLayout.qml + layouts/*)               — bar / launcher / power /
//                                                       clipboard+keys shapes
// Every layout binds to Theme.* tokens, so any palette works with any layout.
import QtQuick
import Quickshell
import Quickshell.Io
import "core"

ShellRoot {
    id: shellRoot

    // The bar is always visible, but its open dropdown belongs to the old
    // variant: wait until Panels has no active/closing panel before swapping
    // to the next bar so a dropdown finishes its exit transition first.
    Loader {
        id: barLoader

        property string wanted: ShellLayout.ready ? ShellLayout.activeBar : ""
        property string shownBar: ""

        function sync() {
            if (!ShellLayout.ready || wanted === "") return
            if (shownBar === wanted) return
            if (shownBar !== "" && Panels.busy) return
            shownBar = wanted
            source = Qt.resolvedUrl("layouts/bars/" + shownBar + "/Host.qml")
        }

        onWantedChanged: sync()
        onShownBarChanged: sync()
        Connections {
            target: Panels
            function onBusyChanged() {
                if (!Panels.busy) barLoader.sync()
            }
        }
        Component.onCompleted: sync()
    }

    // Overlay layout families go through SurfaceHost so an outgoing variant
    // finishes its closing transition before the new one is instantiated.
    SurfaceHost {
        id: launcherHost
        kind: "launcher"
        folder: "launchers"
        ready: ShellLayout.ready
        target: ShellLayout.activeLauncher
    }
    SurfaceHost {
        id: powerHost
        kind: "power"
        folder: "power"
        ready: ShellLayout.ready
        target: ShellLayout.activePower
    }
    SurfaceHost {
        id: menuHost
        kind: "menu"
        folder: "menus"
        ready: ShellLayout.ready
        target: ShellLayout.activeMenu
    }
    SurfaceHost {
        id: mailHost
        kind: "mail"
        folder: "menus"
        ready: ShellLayout.ready
        target: "mail"
    }
    SurfaceHost {
        id: cursorHost
        kind: "cursor"
        folder: "menus"
        ready: ShellLayout.ready
        target: "cursor"
    }
    SurfaceHost {
        id: controlsHost
        kind: "controls"
        folder: "menus"
        ready: ShellLayout.ready
        target: "controls"
    }

    // Instantiate SystemSettings at shell startup so persisted pointer
    // settings (mouse/touchpad speed, scroll, taps) are applied immediately
    // instead of only after the quick settings panel is first opened.
    Item {
        visible: false
        readonly property bool ready: SystemSettings.ready
    }

    LockScreen {}
    Notifications { id: notifRoot }
    ImeOsd {}
    ShellMenu {
        id: shellMenu
    }

    readonly property string railActive: {
        if (shellMenu.open) return "settings"
        if (notifRoot.drawerOpen) return "notifications"
        const ms = menuHost.surface
        if (ms && ms.open) return ms.mode === "keys" ? "keys" : "clipboard"
        const mail = mailHost.surface
        if (mail && mail.open) return "mail"
        const cur = cursorHost.surface
        if (cur && cur.open) return "cursor"
        const ctl = controlsHost.surface
        if (ctl && ctl.open) return "controls"
        const pw = powerHost.surface
        if (pw && pw.open) return "power"
        return ""
    }

    function closeSidePanels(except, instant) {
        const now = !!instant
        if (except !== "settings") {
            if (now) shellMenu.closeNow()
            else if (shellMenu.open) shellMenu.dismiss()
        }
        if (except !== "notifications") {
            if (now) notifRoot.hideHistoryNow()
            else if (notifRoot.drawerOpen || notifRoot.drawerShown) notifRoot.hideHistory()
        }
        if (except !== "clipboard" && except !== "keys") {
            const ms = menuHost.surface
            if (ms) {
                if (now) ms.closeNow()
                else if (ms.open) ms.dismiss()
            }
        }
        if (except !== "mail") {
            const mail = mailHost.surface
            if (mail) {
                if (now) mail.closeNow()
                else if (mail.open) mail.dismiss()
            }
        }
        if (except !== "cursor") {
            const cur = cursorHost.surface
            if (cur) {
                if (now) cur.closeNow()
                else if (cur.open) cur.dismiss()
            }
        }
        if (except !== "controls") {
            const ctl = controlsHost.surface
            if (ctl) {
                if (now) ctl.closeNow()
                else if (ctl.open) ctl.dismiss()
            }
        }
        if (except !== "power") {
            const pw = powerHost.surface
            if (pw) {
                if (now) pw.dismiss()
                else if (pw.open) pw.dismiss()
            }
        }
    }

    function isSidePanel(id) {
        return id === "settings" || id === "controls" || id === "notifications"
            || id === "mail" || id === "clipboard" || id === "keys" || id === "cursor"
    }

    function railPanelWidthFor(id) {
        if (id === "settings") return shellMenu.cardW
        if (id === "notifications") return notifRoot.drawerPanelW
        if (id === "mail") {
            const s = mailHost.surface
            return s ? s.panelW : 0
        }
        if (id === "cursor") {
            const s = cursorHost.surface
            return s ? s.panelW : 0
        }
        if (id === "controls") {
            const s = controlsHost.surface
            return s ? s.panelW : 0
        }
        if (id === "clipboard" || id === "keys") {
            const s = menuHost.surface
            return s ? s.panelW : 0
        }
        return 0
    }

    function openRailPanel(id, instant) {
        if (id === "settings") {
            shellMenu.show("", instant)
        } else if (id === "notifications") {
            notifRoot.showHistory(undefined, false, instant)
        } else if (id === "mail") {
            const s = mailHost.surface
            if (s) s.openWith("mail", instant)
        } else if (id === "cursor") {
            const s = cursorHost.surface
            if (s) s.openWith("cursor", instant)
        } else if (id === "controls") {
            const s = controlsHost.surface
            if (s) s.openWith("controls", instant)
        } else if (id === "clipboard" || id === "keys") {
            const s = menuHost.surface
            if (s) s.openWith(id, instant)
        } else if (id === "power") {
            const s = powerHost.surface
            if (s) s.show()
        }
    }

    function handleRail(id, centerY) {
        const active = shellRoot.railActive
        const y = Number(centerY)
        const hasY = isFinite(y) && y > 0
        if (active === id) {
            shellRoot.closeSidePanels("", false)
            return
        }
        const switching = active !== "" && shellRoot.isSidePanel(active)
            && shellRoot.isSidePanel(id)
        const targetW = shellRoot.railPanelWidthFor(id)
        shellRoot.closeSidePanels(id, true)
        if (switching) {
            // Hand the open panel over to the new target at its current
            // position/size, then glide and resize it to the new icon.
            shellRoot.openRailPanel(id, true)
            if (hasY) ShellLayout.setRailAnchor(y, false)
            if (targetW > 0) ShellLayout.setRailPanelWidth(targetW, false)
        } else {
            if (hasY) ShellLayout.setRailAnchor(y, true)
            if (targetW > 0) ShellLayout.setRailPanelWidth(targetW, true)
            shellRoot.openRailPanel(id, false)
        }
    }

    Timer {
        id: railHoverTimer
        interval: 80
        property string pending: ""
        property real pendingY: 0
        onTriggered: {
            if (pending !== "" && shellRoot.railActive !== pending)
                shellRoot.handleRail(pending, pendingY)
        }
    }

    Component.onCompleted: {
        const y = leftRail.centerFor("mail")
        if (y > 0) ShellLayout.setRailAnchor(y, true)
    }

    LeftRail {
        id: leftRail
        active: shellRoot.railActive
        onTriggered: (id, centerY) => {
            railHoverTimer.stop()
            shellRoot.handleRail(id, centerY)
        }
        onHovered: (id, centerY) => {
            railHoverTimer.pending = id
            railHoverTimer.pendingY = centerY
            railHoverTimer.restart()
        }
    }

    Variants {
        model: Quickshell.screens
        RailSpace {}
    }

    IpcHandler {
        target: "rail"
        function open(id: string) {
            shellRoot.handleRail(id, leftRail.centerFor(id))
        }
    }

    // Central IPC routing: one handler per target no matter which layout
    // variant is mounted, so layout swaps never register duplicate handlers.
    IpcHandler {
        target: "panels"
        function toggle(id: string) { Panels.toggle(id) }
        function close() { Panels.close() }
        function state(): string { return Panels.active }
    }

    IpcHandler {
        target: "launcher"
        function apps() {
            const s = launcherHost.surface
            if (!s || !s.hosted) return
            if (s.open && s.mode === "apps") s.dismiss()
            else s.openWith("apps")
        }
        function windows() {
            const s = launcherHost.surface
            if (!s || !s.hosted) return
            if (s.open && s.mode === "windows") s.dismiss()
            else s.openWith("windows")
        }
        function toggle() {
            const s = launcherHost.surface
            if (!s || !s.hosted) return
            if (s.open) s.dismiss()
            else s.openWith("apps")
        }
        function dismiss() { const s = launcherHost.surface; if (s) s.dismiss() }
        function state(): string {
            const s = launcherHost.surface
            if (!s) return JSON.stringify({ open: false, state: "hidden", progress: 0 })
            return JSON.stringify({
                open: s.open, state: s.lifeState, progress: s.lifeProgress,
                mode: s.mode, selected: s.selected, count: s.filtered.length
            })
        }
    }

    IpcHandler {
        target: "power"
        function toggle() {
            const s = powerHost.surface
            if (!s || !s.hosted) return
            if (s.open) s.dismiss()
            else s.show()
        }
        function menu() { const s = powerHost.surface; if (s && s.hosted) s.show() }
        function dismiss() { const s = powerHost.surface; if (s) s.dismiss() }
        function state(): string {
            const s = powerHost.surface
            if (!s) return JSON.stringify({ open: false, state: "hidden", progress: 0 })
            return JSON.stringify({
                open: s.open, state: s.lifeState, progress: s.lifeProgress,
                selected: s.selected
            })
        }
    }

    IpcHandler {
        target: "openrouter"
        function toggle() { Panels.toggle("openrouter") }
        function state(): string {
            return JSON.stringify({ open: Panels.active === "openrouter", active: Panels.active })
        }
    }

    IpcHandler {
        target: "clipboard"
        function open() {
            const s = menuHost.surface
            if (!s || !s.hosted) return
            if (s.open && s.mode === "clipboard") s.dismiss()
            else s.openWith("clipboard")
        }
        function close() { const s = menuHost.surface; if (s) s.dismiss() }
    }

    IpcHandler {
        target: "keys"
        function open() {
            const s = menuHost.surface
            if (!s || !s.hosted) return
            if (s.open && s.mode === "keys") s.dismiss()
            else s.openWith("keys")
        }
        function close() { const s = menuHost.surface; if (s) s.dismiss() }
    }

    IpcHandler {
        target: "wallpaper"
        function style(id: string) { WallpaperStyle.setStyle(id) }
        function current(): string { return WallpaperStyle.styleId }
    }

    IpcHandler {
        target: "theme"
        function menu() {
            if (shellMenu.open) shellMenu.dismiss()
            else shellMenu.show("")
        }
        function toggle() { shellMenu.toggle("") }
        function system() {
            if (shellMenu.open) shellMenu.dismiss()
            Panels.toggle("quick")
        }
        function tab(name: string) {
            if (name === "system") {
                if (shellMenu.open) shellMenu.dismiss()
                Panels.toggle("quick")
                return
            }
            if (shellMenu.open) shellMenu.setTab(name, true)
            else shellMenu.show(name)
        }
        function dismiss() { shellMenu.dismiss() }
        function next() { Colorway.next() }
        function prev() { Colorway.prev() }
        function set(name: string) {
            if (name === "custom") Colorway.applyCustom(Colorway.custom.base, Colorway.custom.accent)
            else Colorway.applyId(name)
        }
        function custom(base: string, accent: string) { Colorway.applyCustom(base, accent) }
        function current(): string { return Colorway.id }
        function list(): string {
            return Colorway.presets.map(p => p.id).concat(["custom"]).join(",")
        }
        function state(): string {
            return JSON.stringify({
                open: shellMenu.open,
                drawer: shellMenu.lifeState,
                progress: shellMenu.lifeProgress,
                tab: shellMenu.tab,
                tabSlide: Number(shellMenu.tabSlide.toFixed(4)),
                id: Colorway.id,
                label: Colorway.currentLabel,
                custom: Colorway.custom,
                bar: ShellLayout.bar,
                launcher: ShellLayout.launcher,
                power: ShellLayout.power,
                menu: ShellLayout.menu
            })
        }
    }

    IpcHandler {
        target: "system"
        function state(): string {
            return JSON.stringify({
                ready: SystemSettings.ready,
                mouseSpeed: SystemSettings.mouseSpeed,
                touchpadSpeed: SystemSettings.touchpadSpeed,
                touchpadScroll: SystemSettings.touchpadScroll,
                touchpadNatural: SystemSettings.touchpadNatural,
                touchpadTap: SystemSettings.touchpadTap,
                touchpadAvailable: SystemSettings.touchpadAvailable,
                touchpadName: SystemSettings.touchpadName
            })
        }
        function mouse(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setMouseSpeed(x)
        }
        function touchpad(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setTouchpadSpeed(x)
        }
        function scroll(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setTouchpadScroll(x)
        }
        function natural(on: string) { SystemSettings.setTouchpadNatural(on) }
        function tap(on: string) { SystemSettings.setTouchpadTap(on) }
        function brightness(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setBacklight(x)
        }
        function kbd(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setKbdBacklight(x)
        }
        function volume(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setVolume(x)
        }
        function mute() { SystemSettings.toggleMute() }
        function mic(v: string) {
            const x = parseFloat(v)
            if (isFinite(x)) SystemSettings.setMic(x)
        }
        function micmute() { SystemSettings.toggleMicMute() }
    }

    IpcHandler {
        target: "mail"
        function event() { MailState.refresh() }
        function refresh() { MailState.refresh() }
        function seen() { MailState.markSeen() }
        function mark(id: string) { MailState.markRead(id) }
        function open(id: string) { MailState.openItem(id) }
        function toggle() {
            const s = mailHost.surface
            if (!s || !s.hosted) return
            if (s.open && s.mode === "mail") s.dismiss()
            else s.openWith("mail")
        }
        function panel() {
            const s = mailHost.surface
            if (s && s.hosted) s.openWith("mail")
        }
        function close() { const s = mailHost.surface; if (s) s.dismiss() }
        function state(): string {
            const ms = mailHost.surface
            return JSON.stringify({
                ready: MailState.ready,
                error: MailState.errorText,
                configured: MailState.configured,
                unread: MailState.unread,
                fresh: MailState.fresh,
                freshOtp: MailState.freshOtp,
                total: MailState.total,
                items: MailState.items.length,
                accounts: MailState.accounts,
                panelOpen: !!(ms && ms.open),
                panelShown: !!(ms && ms.shown)
            })
        }
    }

    IpcHandler {
        target: "cursor"
        function toggle() {
            const s = cursorHost.surface
            if (!s || !s.hosted) return
            if (s.open && s.mode === "cursor") s.dismiss()
            else s.openWith("cursor")
        }
        function open() {
            const s = cursorHost.surface
            if (s && s.hosted) s.openWith("cursor")
        }
        function close() { const s = cursorHost.surface; if (s) s.dismiss() }
        function state(): string {
            const s = cursorHost.surface
            return JSON.stringify({
                open: !!(s && s.open),
                shown: !!(s && s.shown),
                ready: !!(s && s.ready),
                theme: s ? s.theme : "",
                size: s ? s.size : 0,
                themes: s && s.themes ? s.themes.length : 0,
                error: s ? s.errorText : ""
            })
        }
    }

    IpcHandler {
        target: "bar"
        function variant(id: string) { ShellLayout.setPart("bar", id) }
        function state(): string {
            const variants = ShellLayout.barOptions.map(o => ({
                id: o.id, label: o.label, active: o.id === ShellLayout.bar
            }))
            return JSON.stringify({
                active: ShellLayout.bar,
                variants: variants,
                height: ShellLayout.barHeight,
                ready: ShellLayout.ready
            })
        }
        function list(): string {
            return ShellLayout.barOptions.map(v => v.id).join(",")
        }
    }

    IpcHandler {
        target: "layout"
        function menu() {
            if (shellMenu.open) shellMenu.dismiss()
            else shellMenu.show("layout")
        }
        function toggle() { shellMenu.toggle("layout") }
        function dismiss() { shellMenu.dismiss() }
        function set(part: string, id: string) { ShellLayout.setPart(part, id) }
        function bar(id: string) { ShellLayout.setPart("bar", id) }
        function launcher(id: string) { ShellLayout.setPart("launcher", id) }
        function power(id: string) { ShellLayout.setPart("power", id) }
        function menus(id: string) { ShellLayout.setPart("menu", id) }
        function list(): string {
            return JSON.stringify({
                bar: ShellLayout.barOptions.map(o => o.id),
                launcher: ShellLayout.launcherOptions.map(o => o.id),
                power: ShellLayout.powerOptions.map(o => o.id),
                menus: ShellLayout.menuOptions.map(o => o.id)
            })
        }
        function state(): string {
            return JSON.stringify({
                open: shellMenu.open,
                bar: ShellLayout.bar,
                launcher: ShellLayout.launcher,
                power: ShellLayout.power,
                menu: ShellLayout.menu,
                active: {
                    bar: ShellLayout.activeBar,
                    launcher: ShellLayout.activeLauncher,
                    power: ShellLayout.activePower,
                    menu: ShellLayout.activeMenu
                }
            })
        }
    }
}
