// BarEditorChip.qml — one draggable item on the bar editor's order strip.
// Widget items render their mandatory WidgetRegistry placeholder so the
// preview looks like the real top bar without spawning live widget processes.
// Separators and spacers keep editing affordances.
import QtQuick
import QtQuick.Layouts
import "../../../core"

Item {
    id: chip

    property var editor: null
    property var itemData: ({})
    property int itemIndex: -1
    property real barHeight: 42
    property real sepExtra: 0
    property bool selected: false

    readonly property string type: String(itemData && itemData.type ? itemData.type : "")
    readonly property string itemId: String(itemData && itemData.id ? itemData.id : type)
    readonly property var meta: WidgetRegistry.entry(type)
    readonly property bool isSep: type === "separator"
    readonly property bool isSpacer: type === "spacer"
    readonly property bool isWidget: !isSep && !isSpacer && meta !== null
    readonly property bool isFlex: isSpacer && Number(itemData.flex !== undefined ? itemData.flex : 0) > 0
    readonly property int flexWeight: isFlex ? Math.max(1, Number(itemData.flex || 1)) : 0
    readonly property real fixedW: isSpacer
        ? Math.max(18, Number(itemData.width !== undefined ? itemData.width : 24)) : 0
    readonly property bool pinned: itemData && itemData.pin === "center"
    readonly property bool hiddenItem: itemData && itemData.visible === false
    readonly property real placeholderW: placeholderLoader.item
        ? Math.max(12, placeholderLoader.item.implicitWidth) : 30
    readonly property real placeholderH: placeholderLoader.item
        ? Math.max(12, placeholderLoader.item.implicitHeight) : 16

    implicitWidth: isSep ? 13 : (isSpacer ? (isFlex ? 38 : fixedW) : placeholderW + 16)
    implicitHeight: barHeight
    Layout.preferredWidth: isFlex ? Math.max(34, 38 * Math.min(3, flexWeight)) : implicitWidth
    Layout.preferredHeight: barHeight
    Layout.fillWidth: isFlex
    Layout.maximumWidth: isFlex ? Number.POSITIVE_INFINITY : implicitWidth
    Layout.minimumWidth: isFlex ? 34 : implicitWidth
    Layout.leftMargin: isSep ? sepExtra : 0
    Layout.rightMargin: isSep ? sepExtra : 0
    Layout.alignment: Qt.AlignVCenter
    opacity: hiddenItem ? 0.42 : 1

    HoverHandler { id: hover }

    // ── widget slot: matches BandSlot (transparent, 30 high, 8px padding) ──
    Rectangle {
        id: slotBg

        visible: chip.isWidget
        anchors.centerIn: parent
        width: parent.width
        height: 30
        radius: 15
        color: chip.selected
            ? Theme.alpha(Theme.accent, 0.18)
            : (hover.hovered ? Theme.alpha(Theme.fg, 0.10) : "transparent")
        border.width: chip.selected || hover.hovered ? 1 : 0
        border.color: chip.selected ? Theme.accent : Theme.alpha(Theme.fg, 0.14)

        Loader {
            id: placeholderLoader

            anchors.centerIn: parent
            source: chip.meta && chip.meta.placeholder ? chip.meta.placeholder : ""
            width: item ? item.implicitWidth : 0
            height: item ? item.implicitHeight : 0
        }
    }

    // pin marker only while hovered/selected; the idle preview stays clean
    Text {
        visible: chip.isWidget && chip.pinned && (chip.selected || hover.hovered)
        anchors.right: parent.right
        y: Math.max(0, Math.round((parent.height - 30) / 2) - 3)
        anchors.rightMargin: 1
        z: 3
        text: "◎"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: 8
        font.bold: true
    }

    // ── separator ──────────────────────────────────────────────────────
    Rectangle {
        visible: chip.isSep
        anchors.centerIn: parent
        width: 13
        height: 24
        radius: 6
        color: chip.selected
            ? Theme.alpha(Theme.accent, 0.16)
            : (hover.hovered ? Theme.alpha(Theme.fg, 0.08) : "transparent")
    }
    Rectangle {
        visible: chip.isSep
        anchors.centerIn: parent
        width: 1
        height: 16
        color: chip.selected ? Theme.accent : Theme.alpha(Theme.fg, 0.14)
    }

    // ── spacer (editing affordance; the real bar renders an empty gap) ──
    Rectangle {
        visible: chip.isSpacer
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.max(20, Math.min(24, chip.barHeight - 12))
        radius: 6
        color: chip.selected
            ? Theme.alpha(Theme.accent, 0.20)
            : (hover.hovered ? Theme.alpha(Theme.fg, 0.09) : Theme.alpha(Theme.fg, 0.025))
        border.width: 1
        border.color: chip.selected ? Theme.accent : Theme.alpha(Theme.fg, 0.14)

        Row {
            anchors.centerIn: parent
            spacing: 3

            Text {
                text: "↔"
                color: chip.selected ? Theme.accent : Theme.muted
                font.family: Theme.font
                font.pixelSize: 9
            }
            Text {
                text: chip.isFlex ? "flex ×" + chip.flexWeight : chip.fixedW + "px"
                color: chip.selected ? Theme.accent : Theme.muted
                font.family: Theme.font
                font.pixelSize: 8
                font.bold: chip.selected
            }
        }
    }

    MouseArea {
        id: chipMouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: chip.isSep || chip.isSpacer ? Qt.SizeHorCursor : Qt.OpenHandCursor
        preventStealing: true

        property real pressX: 0
        property real pressY: 0
        property bool mayDrag: false

        onPressed: (mouse) => {
            pressX = mouse.x
            pressY = mouse.y
            mayDrag = true
            if (chip.editor) chip.editor.selectItem(chip.itemId)
        }
        onPositionChanged: (mouse) => {
            if (!pressed || !chip.editor) return
            if (!mayDrag) {
                if (chip.editor.dragActive && chip.editor.dragKind === "item"
                        && chip.editor.dragFrom === chip.itemIndex) {
                    const p = chip.mapToItem(chip.editor.contentRoot, mouse.x, mouse.y)
                    chip.editor.updateDragAt(p.x, p.y)
                }
                return
            }
            if (Math.abs(mouse.x - pressX) > 4 || Math.abs(mouse.y - pressY) > 4) {
                mayDrag = false
                const p = chip.mapToItem(chip.editor.contentRoot, mouse.x, mouse.y)
                chip.editor.beginDrag("item", chip.itemIndex, chip.type, p.x, p.y)
                chip.editor.updateDragAt(p.x, p.y)
            }
        }
        onReleased: (mouse) => {
            if (!mayDrag && chip.editor && chip.editor.dragActive
                    && chip.editor.dragKind === "item"
                    && chip.editor.dragFrom === chip.itemIndex) {
                const p = chip.mapToItem(chip.editor.contentRoot, mouse.x, mouse.y)
                chip.editor.updateDragAt(p.x, p.y)
                chip.editor.endDrag()
            }
            mayDrag = false
        }
        onCanceled: {
            mayDrag = false
            if (chip.editor && chip.editor.dragActive) chip.editor.cancelDrag()
        }
    }

    Component.onCompleted: {
        if (chip.editor) chip.editor.registerChip(chip.itemId, chip)
    }
    Component.onDestruction: {
        if (chip.editor) chip.editor.unregisterChip(chip.itemId, chip)
    }
}
