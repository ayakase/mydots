// BarEntry.qml — one item from the bar schema: a widget, separator or spacer.
// Layout properties let the same component live in a RowLayout across any
// variant's item list.
import QtQuick
import QtQuick.Layouts
import "../../../core"
import "."

Item {
    id: entry

    property var itemData: ({})
    property var bar: null
    property var style: ({})

    readonly property string type: String(itemData && itemData.type ? itemData.type : "")
    readonly property string itemId: String(itemData && itemData.id ? itemData.id : type)
    readonly property var meta: WidgetRegistry.entry(type)
    readonly property bool isSeparator: type === "separator"
    readonly property bool isSpacer: type === "spacer"
    readonly property bool isWidget: !isSeparator && !isSpacer && meta !== null

    readonly property real flex: isSpacer
        ? Math.max(0, Number(itemData.flex !== undefined ? itemData.flex : 0)) : 0
    readonly property real fixedWidth: isSpacer
        ? Math.max(0, Number(itemData.width !== undefined ? itemData.width : 0)) : 0
    readonly property real sepExtra: Math.max(0,
        Number(style && style.sectionGap !== undefined ? style.sectionGap : 6)
        - Number(style && style.spacing !== undefined ? style.spacing : 6))

    readonly property real contentW: isSeparator ? 1
        : isSpacer ? fixedWidth : slot.implicitWidth
    readonly property real contentH: isSeparator ? 16
        : isSpacer ? 1 : slot.implicitHeight

    implicitWidth: contentW
    implicitHeight: contentH
    visible: isWidget ? slot.shouldShow : (isSeparator || isSpacer)

    Layout.fillWidth: true
    Layout.horizontalStretchFactor: isSpacer && flex > 0 ? Math.max(1, Math.round(flex)) : 0
    Layout.preferredWidth: isSpacer ? (flex > 0 ? 12 : fixedWidth) : contentW
    Layout.maximumWidth: isSpacer
        ? (flex > 0 ? Number.POSITIVE_INFINITY : fixedWidth) : contentW
    Layout.minimumWidth: isSpacer ? (flex > 0 ? 12 : fixedWidth)
        : (isSeparator ? 1 : 0)
    Layout.preferredHeight: contentH
    Layout.alignment: Qt.AlignVCenter
    Layout.leftMargin: isSeparator ? sepExtra : 0
    Layout.rightMargin: isSeparator ? sepExtra : 0

    Rectangle {
        visible: entry.isSeparator
        anchors.centerIn: parent
        width: 1
        height: 16
        color: Theme.alpha(Theme.fg, 0.14)
    }

    BarSlot {
        id: slot

        anchors.fill: parent
        itemData: entry.itemData
        bar: entry.bar
        panelId: entry.itemId
    }

    Component.onCompleted: {
        if (entry.bar && entry.isWidget)
            entry.bar.registerSlot(entry.itemId, slot)
    }
    Component.onDestruction: {
        if (entry.bar && entry.isWidget)
            entry.bar.unregisterSlot(entry.itemId, slot)
    }
}
