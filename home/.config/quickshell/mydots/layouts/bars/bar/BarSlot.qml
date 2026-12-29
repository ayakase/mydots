// BarSlot.qml — dynamic widget slot rendered by the data-driven top bar.
// Wraps one widget component from WidgetRegistry in a BandSlot and dispatches
// the generic click / wheel / hover actions.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../core"
import "."

BandSlot {
    id: slot

    property var itemData: ({})
    property var bar: null
    property string panelId: ""
    readonly property var meta: WidgetRegistry.entry(String(itemData && itemData.type ? itemData.type : ""))
    readonly property var widget: widgetLoader.item

    highlighted: !BarEdit.open && (slot.meta && slot.meta.highlighted !== undefined
        ? slot.meta.highlighted : true)
    spacing: slot.meta && slot.meta.spacing !== undefined ? slot.meta.spacing : 6

    readonly property bool shouldShow: {
        if (!slot.meta) return false
        if (slot.itemData && slot.itemData.visible === false) return false
        const w = slot.widget
        if (slot.meta.visibleWhen === "active") return !!w && w.active === true
        if (slot.meta.visibleWhen === "hasWidth") return !!w && w.implicitWidth > 0
        return true
    }

    visible: slot.shouldShow

    onHovered: (active) => {
        if (BarEdit.open) return
        if (!slot.bar || !slot.meta || !slot.meta.panel) return
        if (active) slot.bar.hoverOpen(slot.panelId)
        else slot.bar.hoverLeave(slot.panelId)
    }

    onClicked: {
        if (BarEdit.open) return
        if (!slot.bar || !slot.meta) return
        const action = slot.meta.click || (slot.meta.panel ? "panel" : "none")
        const w = slot.widget
        if (action === "panel") slot.bar.togglePanel(slot.panelId)
        else if (action === "power") { if (w && w.cycle) w.cycle() }
        else if (action === "caffeine") { if (w && w.toggle) w.toggle() }
        else if (action === "media") { if (w && w.toggle) w.toggle() }
        else if (action === "bluetooth") { if (w && w.openManager) w.openManager() }
        else if (action === "notifications") slot.bar.toggleNotifications()
        else if (action === "mail") slot.bar.openMail()
        else if (action === "updates") { if (w && w.openUpdater) w.openUpdater() }
    }

    onWheeled: (delta) => {
        if (BarEdit.open) return
        if (!slot.meta || !slot.widget) return
        if (slot.meta.wheel === "media" && slot.widget.seek)
            slot.widget.seek(delta > 0 ? 1 : -1)
    }

    Loader {
        id: widgetLoader

        source: slot.meta && slot.meta.widget ? slot.meta.widget : ""
        asynchronous: false
        Layout.preferredWidth: item ? item.implicitWidth : 0
        Layout.preferredHeight: item ? item.implicitHeight : 0

        onLoaded: {
            if (!item || !slot.meta) return
            if (slot.meta.bindStats) {
                item.stats = Qt.binding(function() {
                    return slot.bar ? slot.bar.stats : ({})
                })
            }
        }
    }
}
