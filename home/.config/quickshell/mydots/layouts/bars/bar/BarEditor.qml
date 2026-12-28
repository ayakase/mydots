// BarEditor.qml — in-place top-bar editor panel.
//
// Rendered inside the real Bar window below the actual (frozen) top bar.
// All draft/selection/drag state lives in the BarEdit singleton. There is no
// animation and no duplicate top bar: the real bar stays on screen and becomes
// the drag-and-drop surface directly.
import QtQuick
import QtQuick.Layouts
import "../../../core"

Item {
    id: root

    property bool active: true
    property real slide: 0
    readonly property bool wantOpen: BarEdit.open && root.active
    visible: root.active && (root.wantOpen || root.slide > 0.001)
    anchors.fill: parent

    onWantOpenChanged: {
        if (root.wantOpen) root.animateSlide(1)
        else if (root.active) root.animateSlide(0)
    }
    onActiveChanged: {
        if (!root.active) {
            slideAnim.stop()
            root.slide = 0
        } else {
            BarEdit.trashTarget = trashPill
            if (root.wantOpen) root.slide = 1
        }
    }

    function animateSlide(target) {
        slideAnim.stop()
        if (Motion.reduced) {
            root.slide = target
            return
        }
        slideAnim.to = target
        slideAnim.duration = target > 0 ? Motion.card : Motion.normal
        slideAnim.easing.type = target > 0 ? Motion.enter : Motion.exit
        slideAnim.start()
    }

    NumberAnimation {
        id: slideAnim
        target: root
        property: "slide"
        duration: Motion.card
        onFinished: {
            if (!root.wantOpen && root.slide <= 0.001) root.slide = 0
        }
    }

    readonly property var variants: BarEdit.variants
    readonly property var variantKeys: BarEdit.variantKeys
    readonly property var curVariant: BarEdit.curVariant
    readonly property var curItems: BarEdit.curItems
    readonly property var curStyle: BarEdit.curStyle
    readonly property var selectedItem: BarEdit.selectedItem
    readonly property int selectedIndex: BarEdit.selectedIndex
    readonly property var selectedMeta: BarEdit.selectedMeta
    readonly property string selectedVariant: BarEdit.selectedVariant
    readonly property string selectedItemId: BarEdit.selectedItemId
    readonly property var draft: BarEdit.draft
    readonly property bool dirty: BarEdit.dirty
    readonly property string errorText: BarEdit.errorText
    readonly property bool dragActive: BarEdit.dragActive
    readonly property string dragKind: BarEdit.dragKind
    readonly property string dragType: BarEdit.dragType
    readonly property bool overTrash: BarEdit.overTrash
    readonly property bool previewOverflow: BarEdit.barOverflow

    function cancel() { BarEdit.cancel() }
    function applyDraft() { BarEdit.applyDraft() }
    function resetDraft() { BarEdit.resetDraft() }
    function selectVariant(id) { BarEdit.selectVariant(id) }
    function addVariant() { BarEdit.addVariant() }
    function deleteVariant(id) { BarEdit.deleteVariant(id) }
    function useVariant(id) { BarEdit.useVariant(id) }
    function setVariantLabel(t) { BarEdit.setVariantLabel(t) }
    function setStyle(k, v) { BarEdit.setStyle(k, v) }
    function selectItem(id) { BarEdit.selectItem(id) }
    function addItem(type) { BarEdit.addItem(type) }
    function removeItem(id) { BarEdit.removeItem(id) }
    function updateItem(id, fn) { BarEdit.updateItem(id, fn) }
    function nudgeSelected(dir) { BarEdit.nudgeSelected(dir) }
    function beginDrag(kind, from, type, gx, gy) { BarEdit.beginDrag(kind, from, type, gx, gy) }
    function updateDragAt(gx, gy) { BarEdit.updateDragAt(gx, gy) }
    function endDrag() { BarEdit.endDrag() }
    function cancelDrag() { BarEdit.cancelDrag() }

    function syncRename() {
        if (renameField) renameField.text = BarEdit.curVariant
            ? String(BarEdit.curVariant.label || "") : ""
    }

    onVisibleChanged: if (visible) root.syncRename()
    Component.onCompleted: {
        if (root.active) BarEdit.trashTarget = trashPill
        if (root.wantOpen) root.slide = 1
        root.syncRename()
    }
    Component.onDestruction: {
        if (BarEdit.trashTarget === trashPill) BarEdit.trashTarget = null
    }
    Connections {
        target: BarEdit
        function onSelectedVariantChanged() { root.syncRename() }
        function onOpenChanged() { if (BarEdit.open) root.syncRename() }
    }

    // instant dim below the top bar (top bar itself is never covered)
    Rectangle {
        y: BarConfig.activeHeight
        width: parent.width
        height: Math.max(0, parent.height - BarConfig.activeHeight)
        color: Theme.overlay
        opacity: OverlayPrefs.enabled ? root.slide : 0
    }

    MouseArea {
        y: BarConfig.activeHeight
        width: parent.width
        height: Math.max(0, parent.height - BarConfig.activeHeight)
        enabled: root.wantOpen
        onClicked: root.cancel()
    }

    Item {
        id: panelClip

        y: BarConfig.activeHeight
        width: parent.width
        height: Math.max(0, parent.height - BarConfig.activeHeight)
        clip: true
        enabled: root.wantOpen

            Rectangle {
                id: card

                readonly property real maxW: Math.max(520, root.width - 56)
                readonly property real maxH: Math.max(300,
                    root.height - BarConfig.activeHeight - 28)

                width: Math.min(1820, card.maxW)
                height: Math.min(card.maxH, Math.max(280,
                    18 * 2 + 44 + 24
                    + (root.errorText !== "" ? 34 + 12 : 0)
                    + bodyCol.implicitHeight))
                x: Math.round((root.width - width) / 2)
                y: Math.round(Motion.lerp(-(height + 6), 14, root.slide))
                radius: 16
                color: Theme.bg
                border.width: 1
                border.color: Theme.line
                clip: true

            MouseArea { anchors.fill: parent }

            Rectangle {
                id: trashPill

                visible: root.dragActive && root.dragKind === "item"
                z: 30
                anchors.horizontalCenter: parent.horizontalCenter
                y: 25
                width: 124
                height: 30
                radius: 8
                color: root.overTrash
                    ? Theme.alpha(Theme.red, 0.32)
                    : Theme.alpha(Theme.fg, 0.055)
                border.width: 1
                border.color: root.overTrash ? Theme.red : Theme.line

                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        text: "×"
                        color: root.overTrash ? Theme.red : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Text {
                        text: root.overTrash ? "Release to remove" : "Drop to remove"
                        color: root.overTrash ? Theme.red : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: root.overTrash
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // ── header ─────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    spacing: 10

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 10
                        color: Theme.alpha(Theme.accent, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent, 0.42)
                        Text {
                            anchors.centerIn: parent
                            text: "󰀻"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 16
                        }
                    }

                    Column {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Row {
                            spacing: 8

                            Text {
                                text: "Bar editor"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 16
                                font.bold: true
                            }
                            Rectangle {
                                visible: root.curVariant !== null
                                height: 20
                                radius: 7
                                width: variantBadge.implicitWidth + 14
                                color: Theme.alpha(Theme.teal, 0.12)
                                border.width: 1
                                border.color: Theme.alpha(Theme.teal, 0.35)
                                Text {
                                    id: variantBadge
                                    anchors.centerIn: parent
                                    text: root.curVariant ? String(root.curVariant.label || root.selectedVariant) : ""
                                    color: Theme.teal
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }
                        Text {
                            text: "Drag items on the bar above · Reset restores old positions · Apply saves"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.previewOverflow
                        text: "Layout wider than bar — items may clip"
                        color: Theme.yellow
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                        Layout.alignment: Qt.AlignVCenter
                    }


                    Text {
                        visible: root.dirty
                        text: "● Live preview · unsaved"
                        color: Theme.yellow
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // Reset to the layout from when the editor was opened
                    Rectangle {
                        readonly property bool hot: resetMouse.containsMouse && root.dirty
                        Layout.preferredWidth: resetRow.implicitWidth + 26
                        Layout.preferredHeight: 34
                        radius: 10
                        opacity: root.dirty ? 1 : 0.42
                        color: resetMouse.containsMouse && root.dirty
                            ? Theme.alpha(Theme.accent, 0.18) : Theme.alpha(Theme.fg, 0.045)
                        border.width: 1
                        border.color: resetMouse.containsMouse && root.dirty
                            ? Theme.accent : Theme.line

                        Row {
                            id: resetRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "↺"
                                color: root.dirty ? Theme.accent : Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                text: "Reset"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: resetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.dirty) root.resetDraft()
                        }
                    }

                    // Cancel
                    Rectangle {
                        Layout.preferredWidth: cancelRow.implicitWidth + 26
                        Layout.preferredHeight: 34
                        radius: 10
                        color: cancelMouse.containsMouse
                            ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.045)
                        border.width: 1
                        border.color: cancelMouse.containsMouse ? Theme.alpha(Theme.fg, 0.32) : Theme.line

                        Row {
                            id: cancelRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "󰅖"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                            Text {
                                text: "Cancel"
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cancel()
                        }
                    }

                    // Apply
                    Rectangle {
                        Layout.preferredWidth: applyRow.implicitWidth + 30
                        Layout.preferredHeight: 34
                        radius: 10
                        color: applyMouse.containsMouse
                            ? Theme.mix(Theme.accent, Theme.fg, 0.16) : Theme.accent
                        border.width: 1
                        border.color: Theme.accent

                        Row {
                            id: applyRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "󰄬"
                                color: Theme.on
                                font.family: Theme.font
                                font.pixelSize: 11
                            }
                            Text {
                                text: "Apply"
                                color: Theme.on
                                font.family: Theme.font
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: applyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyDraft()
                        }
                    }
                }

                // ── error banner ───────────────────────────────────────
                Rectangle {
                    visible: root.errorText !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? 34 : 0
                    radius: 9
                    color: Theme.alpha(Theme.red, 0.12)
                    border.width: 1
                    border.color: Theme.alpha(Theme.red, 0.45)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6
                        Text {
                            text: "󰅚"
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.errorText
                            color: Theme.red
                            font.family: Theme.font
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                // ── scrollable body ────────────────────────────────────
                Flickable {
                    id: bodyFlick

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: bodyCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: bodyCol.implicitHeight > height

                    Column {
                        id: bodyCol

                        width: bodyFlick.width
                        spacing: 12

                        // ── body: left config · right add + inspector ──
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            Column {
                                Layout.preferredWidth: 320
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                // variants
                                Rectangle {
                                    width: parent.width
                                    height: variantCol.implicitHeight + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: variantCol

                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 7

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            Text {
                                                text: "VARIANTS"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: root.variantKeys.length
                                                    + (root.variantKeys.length === 1 ? " style" : " styles")
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        Repeater {
                                            model: root.variantKeys

                                            delegate: Rectangle {
                                                id: varRow

                                                required property int index
                                                required property string modelData

                                                readonly property string vid: varRow.modelData
                                                readonly property var vdata: root.variants[varRow.vid] || ({})
                                                readonly property bool selected: root.selectedVariant === varRow.vid
                                                readonly property bool isActive: root.draft && root.draft.active === varRow.vid

                                                width: variantCol.width
                                                height: 44
                                                radius: 10
                                                color: varRow.selected
                                                    ? Theme.alpha(Theme.accent, 0.14)
                                                    : (varMouse.containsMouse
                                                        ? Theme.alpha(Theme.fg, 0.075)
                                                        : Theme.alpha(Theme.fg, 0.03))
                                                border.width: 1
                                                border.color: varRow.selected
                                                    ? Theme.accent
                                                    : (varMouse.containsMouse
                                                        ? Theme.alpha(Theme.fg, 0.25) : Theme.line)

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 9
                                                    anchors.rightMargin: 6
                                                    spacing: 7

                                                    Text {
                                                        text: varRow.isActive ? "●" : "○"
                                                        color: varRow.isActive ? Theme.teal : Theme.dim
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                    }

                                                    Column {
                                                        Layout.fillWidth: true
                                                        Layout.alignment: Qt.AlignVCenter
                                                        spacing: 1
                                                        Text {
                                                            width: parent.width
                                                            text: String(varRow.vdata.label || varRow.vid)
                                                            color: varRow.selected ? Theme.accent : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 11
                                                            font.bold: varRow.selected || varRow.isActive
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            text: varRow.isActive
                                                                ? "Active on bar"
                                                                : (varRow.vdata.items ? varRow.vdata.items.length : 0)
                                                                    + " items"
                                                            color: varRow.isActive ? Theme.teal : Theme.dim
                                                            font.family: Theme.font
                                                            font.pixelSize: 8
                                                        }
                                                    }

                                                    // Use on bar
                                                    Rectangle {
                                                        visible: !varRow.isActive
                                                        width: 34
                                                        height: 22
                                                        radius: 6
                                                        color: useMouse.containsMouse
                                                            ? Theme.alpha(Theme.teal, 0.25)
                                                            : Theme.alpha(Theme.teal, 0.10)
                                                        border.width: 1
                                                        border.color: Theme.alpha(Theme.teal, 0.4)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "Use"
                                                            color: Theme.teal
                                                            font.family: Theme.font
                                                            font.pixelSize: 8
                                                            font.bold: true
                                                        }
                                                        MouseArea {
                                                            id: useMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.useVariant(varRow.vid)
                                                        }
                                                    }

                                                    // Delete
                                                    Rectangle {
                                                        visible: root.variantKeys.length > 1
                                                        width: 22
                                                        height: 22
                                                        radius: 6
                                                        color: delMouse.containsMouse
                                                            ? Theme.alpha(Theme.red, 0.22)
                                                            : "transparent"
                                                        border.width: delMouse.containsMouse ? 1 : 0
                                                        border.color: Theme.alpha(Theme.red, 0.45)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "×"
                                                            color: delMouse.containsMouse ? Theme.red : Theme.dim
                                                            font.family: Theme.font
                                                            font.pixelSize: 13
                                                            font.bold: true
                                                        }
                                                        MouseArea {
                                                            id: delMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.deleteVariant(varRow.vid)
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: varMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    z: -1
                                                    onClicked: root.selectVariant(varRow.vid)
                                                }
                                            }
                                        }

                                        // New variant + rename
                                        RowLayout {
                                            width: parent.width
                                            spacing: 6

                                            Rectangle {
                                                Layout.preferredWidth: 104
                                                Layout.preferredHeight: 30
                                                radius: 8
                                                color: newMouse.containsMouse
                                                    ? Theme.alpha(Theme.accent, 0.20)
                                                    : Theme.alpha(Theme.fg, 0.04)
                                                border.width: 1
                                                border.color: newMouse.containsMouse
                                                    ? Theme.accent : Theme.line
                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Text {
                                                        text: "+"
                                                        color: Theme.accent
                                                        font.family: Theme.font
                                                        font.pixelSize: 13
                                                        font.bold: true
                                                    }
                                                    Text {
                                                        text: "New variant"
                                                        color: Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                    }
                                                }
                                                MouseArea {
                                                    id: newMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.addVariant()
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: 8
                                                color: Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: renameField.activeFocus
                                                    ? Theme.accent : Theme.line
                                                TextInput {
                                                    id: renameField
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 9
                                                    anchors.rightMargin: 9
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 10
                                                    selectByMouse: true
                                                    clip: true
                                                    onEditingFinished: root.setVariantLabel(text)
                                                }
                                            }
                                        }
                                    }
                                }

                                // style controls
                                Rectangle {
                                    width: parent.width
                                    height: styleCol.implicitHeight + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: styleCol

                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 4

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            Text {
                                                text: "STYLE"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "live preview above"
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        SliderRow {
                                            width: parent.width
                                            label: "Height"
                                            value: Number(root.curStyle.height || 42)
                                            valueText: Math.round(value) + " px"
                                            min: 24; max: 96; step: 1
                                            onEdited: (v) => root.setStyle("height", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Edge inset"
                                            value: Number(root.curStyle.edgeInset || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 120; step: 1
                                            onEdited: (v) => root.setStyle("edgeInset", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Item spacing"
                                            value: Number(root.curStyle.spacing || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 24; step: 1
                                            onEdited: (v) => root.setStyle("spacing", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Section gap"
                                            value: Number(root.curStyle.sectionGap || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 32; step: 1
                                            onEdited: (v) => root.setStyle("sectionGap", Math.round(v))
                                        }
                                        SliderRow {
                                            width: parent.width
                                            label: "Panel radius"
                                            value: Number(root.curStyle.panelRadius || 0)
                                            valueText: Math.round(value) + " px"
                                            min: 0; max: 52; step: 1
                                            onEdited: (v) => root.setStyle("panelRadius", Math.round(v))
                                        }
                                    }
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                // palette
                                Rectangle {
                                    width: parent.width
                                    height: paletteCol.implicitHeight + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: paletteCol

                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 8

                                        RowLayout {
                                            width: parent.width
                                            height: 20
                                            Text {
                                                text: "ADD ITEMS"
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "click to add at the end · drag up onto the bar"
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 9
                                            }
                                        }

                                        Grid {
                                            id: paletteGrid

                                            width: parent.width
                                            columns: 4
                                            columnSpacing: 6
                                            rowSpacing: 6

                                            Repeater {
                                                model: WidgetRegistry.palette()

                                                delegate: Rectangle {
                                                    id: palTile

                                                    required property var modelData

                                                    readonly property int typeCount: {
                                                        let n = 0
                                                        const arr = root.curItems
                                                        for (let i = 0; i < arr.length; ++i)
                                                            if (arr[i].type === palTile.modelData.type) ++n
                                                        return n
                                                    }

                                                    width: (paletteGrid.width - 18) / 4
                                                    height: 32
                                                    radius: 9
                                                    color: palMouse.pressed
                                                        ? Theme.alpha(Theme.accent, 0.26)
                                                        : (palMouse.containsMouse
                                                            ? Theme.alpha(Theme.accent, 0.16)
                                                            : Theme.alpha(Theme.fg, 0.035))
                                                    border.width: 1
                                                    border.color: palMouse.containsMouse
                                                        ? Theme.accent : Theme.line

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 8
                                                        anchors.rightMargin: 7
                                                        spacing: 5

                                                        Text {
                                                            text: palTile.modelData.icon || "?"
                                                            color: palMouse.containsMouse
                                                                ? Theme.accent : Theme.fg
                                                            opacity: 0.9
                                                            font.family: Theme.font
                                                            font.pixelSize: 10
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: palTile.modelData.label
                                                            color: palMouse.containsMouse
                                                                ? Theme.fg : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: palMouse.containsMouse
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            visible: palTile.typeCount > 0
                                                            text: String(palTile.typeCount)
                                                            color: Theme.dim
                                                            font.family: Theme.font
                                                            font.pixelSize: 8
                                                        }
                                                        Text {
                                                            text: "+"
                                                            color: palMouse.containsMouse
                                                                ? Theme.accent : Theme.muted
                                                            font.family: Theme.font
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: palMouse

                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        acceptedButtons: Qt.LeftButton
                                                        cursorShape: Qt.PointingHandCursor
                                                        preventStealing: true

                                                        property real pressX: 0
                                                        property real pressY: 0
                                                        property bool mayDrag: false

                                                        onPressed: (mouse) => {
                                                            pressX = mouse.x
                                                            pressY = mouse.y
                                                            mayDrag = true
                                                        }
                                                        onPositionChanged: (mouse) => {
                                                            if (!pressed) return
                                                            if (!mayDrag) {
                                                                if (root.dragActive
                                                                        && root.dragKind === "palette"
                                                                        && root.dragType === palTile.modelData.type) {
                                                                    const p = palMouse.mapToItem(root, mouse.x, mouse.y)
                                                                    root.updateDragAt(p.x, p.y)
                                                                }
                                                                return
                                                            }
                                                            if (Math.abs(mouse.x - pressX) > 4
                                                                    || Math.abs(mouse.y - pressY) > 4) {
                                                                mayDrag = false
                                                                const p = palMouse.mapToItem(root, mouse.x, mouse.y)
                                                                root.beginDrag("palette", -1,
                                                                    palTile.modelData.type, p.x, p.y)
                                                                root.updateDragAt(p.x, p.y)
                                                            }
                                                        }
                                                        onReleased: (mouse) => {
                                                            if (!mayDrag && root.dragActive
                                                                    && root.dragKind === "palette"
                                                                    && root.dragType === palTile.modelData.type) {
                                                                const p = palMouse.mapToItem(root, mouse.x, mouse.y)
                                                                root.updateDragAt(p.x, p.y)
                                                                root.endDrag()
                                                            } else if (mayDrag) {
                                                                root.addItem(palTile.modelData.type)
                                                            }
                                                            mayDrag = false
                                                        }
                                                        onCanceled: {
                                                            mayDrag = false
                                                            if (root.dragActive) root.cancelDrag()
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // selected item inspector
                                Rectangle {
                                    width: parent.width
                                    height: (root.selectedItem ? inspectorCol.implicitHeight
                                        : emptyInspector.implicitHeight) + 22
                                    radius: 13
                                    color: Theme.alpha(Theme.fg, 0.028)
                                    border.width: 1
                                    border.color: Theme.line

                                    Column {
                                        id: emptyInspector

                                        visible: root.selectedItem === null
                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 7

                                        Text {
                                            text: "ITEM INSPECTOR"
                                            color: Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                            font.letterSpacing: 1.4
                                        }
                                        Text {
                                            width: parent.width
                                            text: "Click an item on the strip to pin it to the centre, hide it, resize a spacer, move it, or remove it."
                                            color: Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 10
                                            wrapMode: Text.WordWrap
                                            lineHeight: 1.25
                                        }
                                    }

                                    Column {
                                        id: inspectorCol

                                        visible: root.selectedItem !== null
                                        x: 12
                                        y: 11
                                        width: parent.width - 24
                                        spacing: 9

                                        RowLayout {
                                            width: parent.width
                                            height: 26
                                            spacing: 7

                                            Text {
                                                text: root.selectedMeta ? (root.selectedMeta.icon || "?") : "?"
                                                color: Theme.accent
                                                font.family: Theme.font
                                                font.pixelSize: 13
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: root.selectedMeta
                                                    ? root.selectedMeta.label
                                                    : (root.selectedItem ? root.selectedItem.type : "")
                                                color: Theme.fg
                                                font.family: Theme.font
                                                font.pixelSize: 12
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: root.selectedItem
                                                    ? root.selectedItem.type + " · id " + root.selectedItem.id
                                                    : ""
                                                color: Theme.dim
                                                font.family: Theme.font
                                                font.pixelSize: 8
                                                elide: Text.ElideRight
                                            }
                                            // remove
                                            Rectangle {
                                                width: 72
                                                height: 26
                                                radius: 7
                                                color: rmMouse.containsMouse
                                                    ? Theme.alpha(Theme.red, 0.24)
                                                    : Theme.alpha(Theme.red, 0.08)
                                                border.width: 1
                                                border.color: rmMouse.containsMouse
                                                    ? Theme.red : Theme.alpha(Theme.red, 0.35)
                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Text {
                                                        text: "×"
                                                        color: Theme.red
                                                        font.family: Theme.font
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                    }
                                                    Text {
                                                        text: "Remove"
                                                        color: Theme.red
                                                        font.family: Theme.font
                                                        font.pixelSize: 8
                                                        font.bold: true
                                                    }
                                                }
                                                MouseArea {
                                                    id: rmMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.selectedItem)
                                                            root.removeItem(root.selectedItem.id)
                                                    }
                                                }
                                            }
                                        }

                                        // widget options
                                        RowLayout {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.type !== "separator"
                                                && root.selectedItem.type !== "spacer"
                                            width: parent.width
                                            spacing: 7

                                            Rectangle {
                                                id: pinChip

                                                readonly property bool on: root.selectedItem
                                                    && root.selectedItem.pin === "center"
                                                readonly property bool hot: pinMouse.containsMouse
                                                width: pinRow.implicitWidth + 20
                                                height: 28
                                                radius: 8
                                                color: pinChip.on
                                                    ? Theme.alpha(Theme.accent, 0.18)
                                                    : (pinChip.hot
                                                        ? Theme.alpha(Theme.fg, 0.09)
                                                        : Theme.alpha(Theme.fg, 0.035))
                                                border.width: 1
                                                border.color: pinChip.on ? Theme.accent : Theme.line
                                                Row {
                                                    id: pinRow
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Text {
                                                        text: pinChip.on ? "◎" : "○"
                                                        color: pinChip.on ? Theme.accent : Theme.muted
                                                        font.family: Theme.font
                                                        font.pixelSize: 10
                                                    }
                                                    Text {
                                                        text: "Centre pin"
                                                        color: pinChip.on ? Theme.accent : Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: pinChip.on
                                                    }
                                                }
                                                MouseArea {
                                                    id: pinMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.selectedItem)
                                                            root.updateItem(root.selectedItem.id, function(it) {
                                                                if (it.pin === "center") delete it.pin
                                                                else it.pin = "center"
                                                            })
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                id: visChip

                                                readonly property bool on: !root.selectedItem
                                                    || root.selectedItem.visible !== false
                                                readonly property bool hot: visMouse.containsMouse
                                                width: visRow.implicitWidth + 20
                                                height: 28
                                                radius: 8
                                                color: visChip.on
                                                    ? Theme.alpha(Theme.teal, 0.15)
                                                    : Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: visChip.on
                                                    ? Theme.alpha(Theme.teal, 0.55) : Theme.line
                                                Row {
                                                    id: visRow
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    Text {
                                                        text: visChip.on ? "●" : "○"
                                                        color: visChip.on ? Theme.teal : Theme.muted
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                    }
                                                    Text {
                                                        text: "Visible"
                                                        color: visChip.on ? Theme.teal : Theme.fg
                                                        font.family: Theme.font
                                                        font.pixelSize: 9
                                                        font.bold: visChip.on
                                                    }
                                                }
                                                MouseArea {
                                                    id: visMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.selectedItem)
                                                            root.updateItem(root.selectedItem.id, function(it) {
                                                                if (it.visible === false) delete it.visible
                                                                else it.visible = false
                                                            })
                                                    }
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            // move left/right
                                            Rectangle {
                                                width: 28
                                                height: 28
                                                radius: 8
                                                color: mlMouse.containsMouse
                                                    ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: Theme.line
                                                opacity: root.selectedIndex > 0 ? 1 : 0.4
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "←"
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 12
                                                }
                                                MouseArea {
                                                    id: mlMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.nudgeSelected(-1)
                                                }
                                            }
                                            Rectangle {
                                                width: 28
                                                height: 28
                                                radius: 8
                                                color: mrMouse.containsMouse
                                                    ? Theme.alpha(Theme.fg, 0.10) : Theme.alpha(Theme.fg, 0.035)
                                                border.width: 1
                                                border.color: Theme.line
                                                opacity: root.selectedIndex >= 0
                                                    && root.selectedIndex < root.curItems.length - 1 ? 1 : 0.4
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "→"
                                                    color: Theme.fg
                                                    font.family: Theme.font
                                                    font.pixelSize: 12
                                                }
                                                MouseArea {
                                                    id: mrMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.nudgeSelected(1)
                                                }
                                            }
                                        }

                                        Text {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.pin === "center"
                                            width: parent.width
                                            text: "Pinned items sit at the true screen centre; the remaining items flow to their left and right."
                                            color: Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            wrapMode: Text.WordWrap
                                        }

                                        // spacer options
                                        Column {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.type === "spacer"
                                            width: parent.width
                                            spacing: 7

                                            RowLayout {
                                                width: parent.width
                                                spacing: 7

                                                Rectangle {
                                                    id: flexChip

                                                    readonly property bool on: root.selectedItem
                                                        && root.selectedItem.flex !== undefined
                                                        && Number(root.selectedItem.flex) > 0
                                                    readonly property bool hot: flexMouse.containsMouse
                                                    width: flexRow.implicitWidth + 20
                                                    height: 28
                                                    radius: 8
                                                    color: flexChip.on
                                                        ? Theme.alpha(Theme.accent, 0.18)
                                                        : (flexChip.hot
                                                            ? Theme.alpha(Theme.fg, 0.09)
                                                            : Theme.alpha(Theme.fg, 0.035))
                                                    border.width: 1
                                                    border.color: flexChip.on ? Theme.accent : Theme.line
                                                    Row {
                                                        id: flexRow
                                                        anchors.centerIn: parent
                                                        spacing: 5
                                                        Text {
                                                            text: flexChip.on ? "●" : "○"
                                                            color: flexChip.on ? Theme.accent : Theme.muted
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                        }
                                                        Text {
                                                            text: "Flexible"
                                                            color: flexChip.on ? Theme.accent : Theme.fg
                                                            font.family: Theme.font
                                                            font.pixelSize: 9
                                                            font.bold: flexChip.on
                                                        }
                                                    }
                                                    MouseArea {
                                                        id: flexMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (!root.selectedItem) return
                                                            root.updateItem(root.selectedItem.id, function(it) {
                                                                if (Number(it.flex) > 0) {
                                                                    it.width = 24
                                                                    delete it.flex
                                                                } else {
                                                                    it.flex = 1
                                                                    delete it.width
                                                                }
                                                            })
                                                        }
                                                    }
                                                }

                                                Text {
                                                    text: flexChip.on
                                                        ? "takes leftover space, weighted by the flex value"
                                                        : "fixed empty width"
                                                    color: Theme.dim
                                                    font.family: Theme.font
                                                    font.pixelSize: 9
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            SliderRow {
                                                visible: flexChip.on
                                                width: parent.width
                                                label: "Flex weight"
                                                value: root.selectedItem
                                                    ? Number(root.selectedItem.flex || 1) : 1
                                                valueText: Math.round(value) + "×"
                                                min: 1; max: 8; step: 1
                                                onEdited: (v) => {
                                                    if (root.selectedItem)
                                                        root.updateItem(root.selectedItem.id,
                                                            function(it) { it.flex = Math.round(v); delete it.width })
                                                }
                                            }
                                            SliderRow {
                                                visible: !flexChip.on
                                                width: parent.width
                                                label: "Fixed width"
                                                value: root.selectedItem
                                                    ? Number(root.selectedItem.width || 24) : 24
                                                valueText: Math.round(value) + " px"
                                                min: 1; max: 200; step: 1
                                                onEdited: (v) => {
                                                    if (root.selectedItem)
                                                        root.updateItem(root.selectedItem.id,
                                                            function(it) { it.width = Math.round(v); delete it.flex })
                                                }
                                            }
                                        }

                                        // separator hint
                                        Text {
                                            visible: root.selectedItem !== null
                                                && root.selectedItem.type === "separator"
                                            width: parent.width
                                            text: "A thin divider. Section gap adds extra margin around separators."
                                            color: Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            }
    }

    // drop insertion indicator on the bar
    Rectangle {
        visible: BarEdit.dragActive && BarEdit.dropValid
        z: 55
        x: BarEdit.indicatorX
        y: BarEdit.indicatorY
        width: 3
        height: BarEdit.indicatorH
        radius: 1.5
        color: Theme.accent
    }

    // floating drag proxy
    Rectangle {
        id: dragProxy

        visible: BarEdit.dragActive
        z: 100
        x: Math.round(BarEdit.dragX - width / 2)
        y: Math.round(BarEdit.dragY - height / 2)
        width: proxyRow.implicitWidth + 22
        height: 30
        radius: 9
        color: BarEdit.overTrash
            ? Theme.alpha(Theme.red, 0.35) : Theme.alpha(Theme.accent, 0.24)
        border.width: 1
        border.color: BarEdit.overTrash ? Theme.red : Theme.accent
        opacity: 0.94

        Row {
            id: proxyRow
            anchors.centerIn: parent
            spacing: 5

            readonly property var entry: WidgetRegistry.entry(BarEdit.dragType)

            Text {
                text: proxyRow.entry ? (proxyRow.entry.icon || "?") : "?"
                color: BarEdit.overTrash ? Theme.red : Theme.accent
                font.family: Theme.font
                font.pixelSize: 11
            }
            Text {
                text: proxyRow.entry ? proxyRow.entry.label : BarEdit.dragType
                color: BarEdit.overTrash ? Theme.red : Theme.fg
                font.family: Theme.font
                font.pixelSize: 10
                font.bold: true
            }
        }
    }
}
