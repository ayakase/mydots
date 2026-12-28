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

    // ── inline edit overlays: shown only while the bar editor is open ──
    Rectangle {
        id: editBg

        visible: BarEdit.open && !entry.isSpacer && !entry.isSeparator
            && (BarEdit.selectedItemId === entry.itemId || editMouse.containsMouse)
        anchors.centerIn: parent
        width: parent.width
        height: Math.min(30, Math.max(18, parent.height))
        radius: 15
        color: BarEdit.selectedItemId === entry.itemId
            ? Theme.alpha(Theme.accent, 0.18) : Theme.alpha(Theme.fg, 0.10)
        border.width: 1
        border.color: BarEdit.selectedItemId === entry.itemId
            ? Theme.accent : Theme.alpha(Theme.fg, 0.14)
        z: 5
    }

    Rectangle {
        visible: BarEdit.open && entry.isSeparator
            && (BarEdit.selectedItemId === entry.itemId || editMouse.containsMouse)
        anchors.centerIn: parent
        width: 14
        height: 24
        radius: 6
        color: BarEdit.selectedItemId === entry.itemId
            ? Theme.alpha(Theme.accent, 0.18) : Theme.alpha(Theme.fg, 0.10)
        border.width: 1
        border.color: BarEdit.selectedItemId === entry.itemId
            ? Theme.accent : Theme.alpha(Theme.fg, 0.14)
        z: 5
    }

    Rectangle {
        visible: BarEdit.open && entry.isSpacer
        anchors.centerIn: parent
        width: Math.max(14, parent.width - 4)
        height: 24
        radius: 6
        color: BarEdit.selectedItemId === entry.itemId
            ? Theme.alpha(Theme.accent, 0.16)
            : (editMouse.containsMouse ? Theme.alpha(Theme.fg, 0.08)
                : Theme.alpha(Theme.fg, 0.025))
        border.width: 1
        border.color: BarEdit.selectedItemId === entry.itemId
            ? Theme.accent : Theme.alpha(Theme.fg, 0.12)
        z: 5

        Row {
            anchors.centerIn: parent
            spacing: 3
            Text {
                text: "↔"
                color: BarEdit.selectedItemId === entry.itemId ? Theme.accent : Theme.muted
                font.family: Theme.font
                font.pixelSize: 9
            }
            Text {
                text: entry.flex > 0 ? "flex ×" + Math.round(entry.flex)
                    : Math.round(entry.fixedWidth) + "px"
                color: BarEdit.selectedItemId === entry.itemId ? Theme.accent : Theme.muted
                font.family: Theme.font
                font.pixelSize: 8
                font.bold: BarEdit.selectedItemId === entry.itemId
            }
        }
    }

    MouseArea {
        id: editMouse

        visible: BarEdit.open
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: entry.isSeparator ? 14 : parent.width
        height: entry.isSeparator ? 28
            : (entry.isSpacer && entry.bar ? entry.bar.bandHeight : Math.max(parent.height, 30))
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: entry.isSeparator || entry.isSpacer ? Qt.SizeHorCursor : Qt.OpenHandCursor
        preventStealing: true
        z: 10

        property real pressX: 0
        property real pressY: 0
        property bool mayDrag: false

        function dragFromHere() {
            return BarEdit.dragActive && BarEdit.dragKind === "item"
                && BarEdit.dragFrom === BarEdit.itemIndexById(entry.itemId)
        }

        onPressed: (mouse) => {
            pressX = mouse.x
            pressY = mouse.y
            mayDrag = true
            BarEdit.selectItem(entry.itemId)
        }
        onPositionChanged: (mouse) => {
            if (!pressed || !BarEdit.coordRoot) return
            if (!mayDrag) {
                if (dragFromHere()) {
                    const p = editMouse.mapToItem(BarEdit.coordRoot, mouse.x, mouse.y)
                    BarEdit.updateDragAt(p.x, p.y)
                }
                return
            }
            if (Math.abs(mouse.x - pressX) > 4 || Math.abs(mouse.y - pressY) > 4) {
                mayDrag = false
                const p = editMouse.mapToItem(BarEdit.coordRoot, mouse.x, mouse.y)
                BarEdit.beginDrag("item", BarEdit.itemIndexById(entry.itemId), entry.type, p.x, p.y)
                BarEdit.updateDragAt(p.x, p.y)
            }
        }
        onReleased: (mouse) => {
            if (!mayDrag && dragFromHere()) {
                if (BarEdit.coordRoot) {
                    const p = editMouse.mapToItem(BarEdit.coordRoot, mouse.x, mouse.y)
                    BarEdit.updateDragAt(p.x, p.y)
                }
                BarEdit.endDrag()
            }
            mayDrag = false
        }
        onCanceled: {
            mayDrag = false
            if (BarEdit.dragActive) BarEdit.cancelDrag()
        }
    }

    Component.onCompleted: {
        if (entry.bar && entry.isWidget)
            entry.bar.registerSlot(entry.itemId, slot)
        BarEdit.registerItem(entry.itemId, entry)
    }
    Component.onDestruction: {
        if (entry.bar && entry.isWidget)
            entry.bar.unregisterSlot(entry.itemId, slot)
        BarEdit.unregisterItem(entry.itemId, entry)
    }
}
