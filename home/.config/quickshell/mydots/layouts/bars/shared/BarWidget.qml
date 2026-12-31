// BarWidget.qml — one interactive widget slot inside a code-defined bar.
// Loads a widget from WidgetRegistry around a BandSlot, wires its dropdown
// panel into the enclosing BarScaffold and dispatches click / wheel actions.
import QtQuick
import QtQuick.Layouts
import "../../../core"
import "."

BandSlot {
    id: slot

    property var bar: null
    property string type: ""
    // Optional unique panel key (defaults to the widget type).
    property string panelKey: ""
    property bool shown: true

    readonly property string effectiveId: slot.panelKey !== "" ? slot.panelKey : slot.type
    readonly property var meta: WidgetRegistry.entry(slot.type)
    readonly property var widget: widgetLoader.item

    highlighted: slot.shown && (slot.meta && slot.meta.highlighted !== undefined
        ? slot.meta.highlighted : true)
    spacing: slot.meta && slot.meta.spacing !== undefined ? slot.meta.spacing : 6

    readonly property bool shouldShow: {
        if (!slot.meta) return false
        const w = slot.widget
        if (slot.meta.visibleWhen === "active") return !!w && w.active === true
        if (slot.meta.visibleWhen === "hasWidth") return !!w && w.implicitWidth > 0
        return true
    }

    visible: slot.shown && slot.shouldShow

    onHovered: (active) => {
        if (!slot.bar || !slot.meta || !slot.meta.panel) return
        if (active) slot.bar.hoverOpen(slot.effectiveId)
        else slot.bar.hoverLeave(slot.effectiveId)
    }

    onClicked: {
        if (!slot.bar || !slot.meta) return
        const action = slot.meta.click || (slot.meta.panel ? "panel" : "none")
        const w = slot.widget
        if (action === "panel") slot.bar.togglePanel(slot.effectiveId)
        else if (action === "power") { if (w && w.cycle) w.cycle() }
        else if (action === "caffeine") { if (w && w.toggle) w.toggle() }
        else if (action === "media") { if (w && w.toggle) w.toggle() }
        else if (action === "bluetooth") { if (w && w.openManager) w.openManager() }
        else if (action === "notifications") slot.bar.toggleNotifications()
        else if (action === "mail") slot.bar.openMail()
        else if (action === "updates") { if (w && w.openUpdater) w.openUpdater() }
    }

    onWheeled: (delta) => {
        if (!slot.meta || !slot.widget) return
        if (slot.meta.wheel === "media" && slot.widget.seek)
            slot.widget.seek(delta > 0 ? 1 : -1)
    }

    Component.onCompleted: {
        if (slot.bar && slot.meta && slot.meta.panel)
            slot.bar.addPanel(slot.effectiveId, slot.meta, slot)
    }
    Component.onDestruction: {
        if (slot.bar && slot.meta && slot.meta.panel)
            slot.bar.removePanel(slot.effectiveId, slot)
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
