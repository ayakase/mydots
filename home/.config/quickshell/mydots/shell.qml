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
    Loader { source: ShellLayout.ready ? Qt.resolvedUrl("layouts/bars/" + ShellLayout.activeBar + "/Host.qml") : "" }
    Loader { source: ShellLayout.ready ? Qt.resolvedUrl("layouts/launchers/" + ShellLayout.activeLauncher + "/Host.qml") : "" }
    Loader { source: ShellLayout.ready ? Qt.resolvedUrl("layouts/power/" + ShellLayout.activePower + "/Host.qml") : "" }
    Loader { source: ShellLayout.ready ? Qt.resolvedUrl("layouts/menus/" + ShellLayout.activeMenu + "/Host.qml") : "" }

    LockScreen {}
    Notifications {}
    ShellMenu { id: shellMenu }

    IpcHandler {
        target: "theme"
        function menu() { shellMenu.show("colours") }
        function toggle() { shellMenu.toggle("colours") }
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
        target: "layout"
        function menu() { shellMenu.show("layout") }
        function toggle() { shellMenu.toggle("layout") }
        function dismiss() { shellMenu.dismiss() }
        function set(part: string, id: string) { ShellLayout.setPart(part, id) }
        function bar(id: string) { ShellLayout.setPart("bar", id) }
        function launcher(id: string) { ShellLayout.setPart("launcher", id) }
        function power(id: string) { ShellLayout.setPart("power", id) }
        function menus(id: string) { ShellLayout.setPart("menu", id) }
        function preset(name: string) { ShellLayout.setPreset(name) }
        function preview(part: string, id: string) {
            ShellLayout.previewPart(part, id)
            const kind = part === "launcher" ? "launcher"
                : part === "power" ? "power"
                : part === "menu" ? "menu" : ""
            if (kind !== "") Preview.request(kind, "apps")
        }
        function unpreview() {
            Preview.clear()
            ShellLayout.clearAllPreviews()
        }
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
                menu: ShellLayout.menu
            })
        }
    }
}
