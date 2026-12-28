// BarEditorChip.qml — one draggable item on the bar editor's order strip.
// Renders a compact stand-in for a widget, separator or spacer (never the
// live widget itself, so editing never spawns duplicate polling processes).
import QtQuick
import QtQuick.Layouts
import "../../../core"

Item {
    id: chip

    property var editor: null
    property var itemData: ({})
    property int itemIndex: -1
    property real barHeight: 42
    property bool selected: false

    readonly property string type: String(itemData && itemData.type ? itemData.type : "")
    readonly property string itemId: String(itemData && itemData.id ? itemData.id : type)
    readonly property var meta: WidgetRegistry.entry(type)
    readonly property bool isSep: type === "separator"
    readonly property bool isSpacer: type === "spacer"
    readonly property bool isFlex: isSpacer && Number(itemData.flex !== undefined ? itemData.flex : 0) > 0
    readonly property int flexWeight: isFlex ? Math.max(1, Number(itemData.flex || 1)) : 0
    readonly property real fixedW: isSpacer
        ? Math.max(18, Number(itemData.width !== undefined ? itemData.width : 24)) : 0
    readonly property string label: meta && meta.short
        ? meta.short : (meta && meta.label ? meta.label : type)
    readonly property string icon: meta && meta.icon ? meta.icon : "?"
    readonly property bool pinned: itemData && itemData.pin === "center"
    readonly property bool hiddenItem: itemData && itemData.visible === false

    implicitWidth: isSep ? 22 : (isSpacer ? (isFlex ? 38 : fixedW) : pill.implicitWidth)
    implicitHeight: barHeight
    Layout.preferredWidth: isFlex ? Math.max(34, 38 * Math.min(3, flexWeight)) : implicitWidth
    Layout.preferredHeight: barHeight
    Layout.fillWidth: isFlex
    Layout.maximumWidth: isFlex ? Number.POSITIVE_INFINITY : implicitWidth
    Layout.minimumWidth: isFlex ? 34 : implicitWidth
    Layout.alignment: Qt.AlignVCenter
    opacity: hiddenItem ? 0.42 : 1

    HoverHandler { id: hover }

    // ── separator ──────────────────────────────────────────────────────
    Rectangle {
        visible: chip.isSep
        anchors.centerIn: parent
        width: 2
        height: Math.max(12, Math.min(20, chip.barHeight - 14))
        radius: 1
        color: chip.selected ? Theme.accent : Theme.alpha(Theme.fg, 0.26)
    }

    // ── spacer ─────────────────────────────────────────────────────────
    Rectangle {
        visible: chip.isSpacer
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.max(20, Math.min(24, chip.barHeight - 12))
        radius: 6
        color: chip.selected
            ? Theme.alpha(Theme.accent, 0.20)
            : (hover.hovered ? Theme.alpha(Theme.fg, 0.09) : Theme.alpha(Theme.fg, 0.03))
        border.width: 1
        border.color: chip.selected ? Theme.accent : Theme.alpha(Theme.fg, 0.16)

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

    // ── widget pill ────────────────────────────────────────────────────
    Rectangle {
        id: pill

        visible: !chip.isSep && !chip.isSpacer
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.max(22, Math.min(28, chip.barHeight - 12))
        radius: 8
        color: chip.selected
            ? Theme.alpha(Theme.accent, 0.22)
            : (hover.hovered
                ? Theme.alpha(Theme.fg, 0.10)
                : Theme.alpha(Theme.fg, 0.055))
        border.width: 1
        border.color: chip.selected
            ? Theme.accent
            : Theme.alpha(Theme.fg, 0.10)

        implicitWidth: pillRow.implicitWidth + 14

        Row {
            id: pillRow

            anchors.centerIn: parent
            spacing: 4

            Text {
                text: chip.icon
                color: chip.selected ? Theme.accent : Theme.fg
                opacity: 0.9
                font.family: Theme.font
                font.pixelSize: 9
            }
            Text {
                text: chip.label
                color: chip.selected ? Theme.accent : Theme.fg
                font.family: Theme.font
                font.pixelSize: 9
                font.bold: chip.selected
            }
            Text {
                visible: chip.pinned
                text: "◎"
                color: Theme.accent
                font.family: Theme.font
                font.pixelSize: 9
                font.bold: true
            }
            Text {
                visible: chip.hiddenItem
                text: "hide"
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 7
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
