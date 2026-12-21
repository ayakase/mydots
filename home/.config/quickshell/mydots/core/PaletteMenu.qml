// PaletteMenu.qml — colour palette picker (Super+N). Presets are grouped by
// family (sci-fi / aero / sakura); the last section builds a custom palette
// from a base (dark/light) and an accent hue. Colours apply live so they can
// be previewed, and are also pushed to Hyprland borders and kitty.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool open: false
    property bool closing: false
    property bool overlayIn: false
    property bool panelIn: false
    property bool hoverReady: false
    property string page: "list"
    property int selected: 0

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function familyLabel(f) {
        if (f === "scifi") return "SCI-FI"
        if (f === "aero") return "FRUTIGER AERO"
        if (f === "sakura") return "SAKURA"
        return f.toUpperCase()
    }

    readonly property var rows: {
        const out = []
        let last = ""
        const presets = Colorway.presets
        for (let i = 0; i < presets.length; ++i) {
            const p = presets[i]
            if (p.family !== last) {
                out.push({ kind: "head", text: root.familyLabel(p.family) })
                last = p.family
            }
            out.push({ kind: "palette", id: p.id })
        }
        out.push({ kind: "head", text: "CUSTOM" })
        out.push({ kind: "custom" })
        return out
    }

    function isSelectable(row) {
        return !!row && row.kind !== "head"
    }

    function firstIndex() {
        for (let i = 0; i < root.rows.length; ++i)
            if (root.isSelectable(root.rows[i])) return i
        return 0
    }

    function selectedRow() {
        return root.rows[root.selected] || null
    }

    function currentRowIndex() {
        if (Colorway.id === "custom") {
            for (let i = 0; i < root.rows.length; ++i)
                if (root.rows[i].kind === "custom") return i
        } else {
            for (let i = 0; i < root.rows.length; ++i)
                if (root.rows[i].id === Colorway.id) return i
        }
        return root.firstIndex()
    }

    function show() {
        root.page = "list"
        root.selected = root.currentRowIndex()
        root.open = true
        root.closing = false
        root.overlayIn = true
        root.panelIn = false
        root.hoverReady = false
        panelTimer.restart()
        hoverTimer.restart()
    }

    function dismiss() {
        if (!root.open && !root.closing) return
        root.closing = true
        root.open = false
        root.panelIn = false
        overlayOutTimer.restart()
        closeTimer.restart()
    }

    function toggle() {
        if (root.open) root.dismiss()
        else root.show()
    }

    function move(delta) {
        const n = root.rows.length
        if (n === 0) return
        let i = root.selected
        for (let step = 0; step < n; ++step) {
            i = (i + delta + n) % n
            if (root.isSelectable(root.rows[i])) {
                root.selected = i
                return
            }
        }
    }

    function quick(index) {
        const p = Colorway.presets[index]
        if (p) Colorway.applyId(p.id)
        root.selected = root.currentRowIndex()
    }

    function activate() {
        const row = root.selectedRow()
        if (!row) return
        if (row.kind === "palette") {
            if (Colorway.id === row.id) {
                root.dismiss()
                return
            }
            Colorway.applyId(row.id)
            root.selected = root.currentRowIndex()
        } else if (row.kind === "custom") {
            root.page = "custom"
            root.selected = 0
            root.panelIn = true
        }
    }

    Timer {
        id: panelTimer
        interval: 120
        onTriggered: if (root.open) root.panelIn = true
    }

    Timer {
        id: overlayOutTimer
        interval: 100
        onTriggered: if (!root.open) root.overlayIn = false
    }

    Timer {
        id: closeTimer
        interval: 260
        onTriggered: root.closing = false
    }

    Timer {
        id: hoverTimer
        interval: 160
        onTriggered: root.hoverReady = true
    }

    PanelWindow {
        id: win

        visible: root.open || root.closing
        screen: root.targetScreen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-theme"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Shortcut { sequence: "Up"; onActivated: if (root.page === "list") root.move(-1) }
        Shortcut { sequence: "Left"; onActivated: if (root.page === "list") root.move(-1) }
        Shortcut { sequence: "Down"; onActivated: if (root.page === "list") root.move(1) }
        Shortcut { sequence: "Right"; onActivated: if (root.page === "list") root.move(1) }
        Shortcut {
            sequence: "Escape"
            onActivated: {
                if (root.page === "custom") {
                    root.page = "list"
                    root.selected = root.currentRowIndex()
                } else {
                    root.dismiss()
                }
            }
        }
        Shortcut { sequence: "Return"; onActivated: if (root.page === "list") root.activate() }
        Shortcut { sequence: "Enter"; onActivated: if (root.page === "list") root.activate() }
        Shortcut { sequence: "C"; onActivated: { root.page = "custom"; root.selected = 0 } }
        Shortcut { sequence: "1"; onActivated: root.quick(0) }
        Shortcut { sequence: "2"; onActivated: root.quick(1) }
        Shortcut { sequence: "3"; onActivated: root.quick(2) }
        Shortcut { sequence: "4"; onActivated: root.quick(3) }
        Shortcut { sequence: "5"; onActivated: root.quick(4) }
        Shortcut { sequence: "6"; onActivated: root.quick(5) }
        Shortcut { sequence: "7"; onActivated: root.quick(6) }
        Shortcut { sequence: "8"; onActivated: root.quick(7) }
        Shortcut { sequence: "9"; onActivated: root.quick(8) }

        // fullscreen dim: fades in first, never scales with the card
        Rectangle {
            anchors.fill: parent
            color: Theme.overlay
            opacity: root.overlayIn ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.dismiss()
            }
        }

        Rectangle {
            id: card

            width: 540
            height: content.implicitHeight + 36
            anchors.centerIn: parent
            radius: 24
            color: Theme.bg
            border.width: 1
            border.color: Theme.line

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Theme.solid(Theme.cardTop) }
                GradientStop { position: 1.0; color: Theme.solid(Theme.cardBottom) }
            }

            opacity: root.panelIn ? 1 : 0
            scale: root.panelIn ? 1 : 0.95

            Behavior on height {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: root.panelIn ? 190 : 130; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.panelIn ? 220 : 130; easing.type: Easing.OutCubic }
            }

            MouseArea { anchors.fill: parent }

            // same rounded silhouette as the card so the sheen never reaches
            // the corner cut-outs
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: parent.radius - 1
                opacity: 0.5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.sheen }
                    GradientStop { position: Math.min(1.0, 90 / Math.max(1, card.height - 2)); color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                }
            }

            Column {
                id: content

                x: 20
                y: 18
                width: card.width - 40
                spacing: 10

                RowLayout {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "󰏘"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 15
                    }
                    Text {
                        text: root.page === "list" ? "Colours" : "Custom palette"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 15
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.page === "list"
                            ? "colours only — layouts stay put"
                            : "base + accent, derived automatically"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 11
                    }
                    Text {
                        text: root.page === "list" ? "↑↓ · ↵ · esc" : "esc · back"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.line
                }

                Column {
                    id: listCol

                    width: parent.width
                    spacing: 2
                    visible: root.page === "list"

                    Repeater {
                        model: root.rows

                        delegate: Item {
                            id: rowItem

                            required property var modelData
                            required property int index

                            readonly property bool head: rowItem.modelData.kind === "head"
                            readonly property bool customRow: rowItem.modelData.kind === "custom"
                            readonly property bool active: rowItem.customRow
                                ? Colorway.id === "custom"
                                : rowItem.modelData.id === Colorway.id
                            readonly property var preset: rowItem.head ? null
                                : (rowItem.customRow
                                    ? Colorway.customTokens()
                                    : (Colorway.presets.find(p => p.id === rowItem.modelData.id) || null))
                            readonly property bool sel: rowItem.index === root.selected && !rowItem.head

                            width: listCol.width
                            height: rowItem.head ? 26 : 48

                            // family heading
                            Text {
                                visible: rowItem.head
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                text: rowItem.head ? rowItem.modelData.text : ""
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 1.4
                            }

                            Rectangle {
                                visible: !rowItem.head
                                anchors.fill: parent
                                radius: 12
                                color: rowItem.sel
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                    : (rowHover.hovered
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09)
                                        : "transparent")
                                border.width: rowItem.sel ? 1 : 0
                                border.color: Theme.accentSoft

                                Behavior on color { ColorAnimation { duration: 110 } }
                            }

                            HoverHandler {
                                id: rowHover
                                enabled: !rowItem.head
                                onHoveredChanged: {
                                    if (hovered && root.hoverReady) root.selected = rowItem.index
                                }
                            }

                            // preview chip
                            Rectangle {
                                visible: !rowItem.head
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 50
                                height: 32
                                radius: 9
                                color: rowItem.preset ? rowItem.preset.bg : "transparent"
                                border.width: 1
                                border.color: Theme.line

                                Rectangle {
                                    x: 6
                                    y: 6
                                    width: 24
                                    height: 7
                                    radius: 3.5
                                    color: rowItem.preset
                                        ? rowItem.preset.accent
                                        : Qt.rgba(1, 1, 1, 0)
                                }
                                Rectangle {
                                    x: 6
                                    y: 17
                                    width: 15
                                    height: 4
                                    radius: 2
                                    color: rowItem.preset
                                        ? rowItem.preset.fg
                                        : Qt.rgba(1, 1, 1, 0)
                                    opacity: 0.6
                                }
                                Rectangle {
                                    x: 24
                                    y: 17
                                    width: 18
                                    height: 4
                                    radius: 2
                                    color: rowItem.preset
                                        ? rowItem.preset.teal
                                        : Qt.rgba(1, 1, 1, 0)
                                    opacity: 0.85
                                }
                            }

                            Text {
                                visible: !rowItem.head
                                x: 72
                                y: 7
                                text: rowItem.customRow ? "Custom…"
                                    : (rowItem.preset ? rowItem.preset.label : "")
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 12
                                font.bold: rowItem.sel || rowItem.active
                            }

                            Text {
                                visible: !rowItem.head
                                x: 72
                                y: 24
                                width: parent.width - 72 - (activeBadge.visible ? activeBadge.width + 24 : 40)
                                text: rowItem.customRow
                                    ? (Colorway.id === "custom"
                                        ? Colorway.custom.base + " base · " + Colorway.custom.accent
                                        : "pick a base and an accent hue")
                                    : (rowItem.preset ? rowItem.preset.desc : "")
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                id: activeBadge

                                visible: !rowItem.head && rowItem.active
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: activeLabel.implicitWidth + 14
                                height: 20
                                radius: 10
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)

                                Text {
                                    id: activeLabel
                                    anchors.centerIn: parent
                                    text: "active"
                                    color: Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: !rowItem.head
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selected = rowItem.index
                                    root.activate()
                                }
                            }
                        }
                    }
                }

                // ── custom page ────────────────────────────────────────
                Column {
                    id: customCol

                    width: parent.width
                    spacing: 10
                    visible: root.page === "custom"

                    Text {
                        text: "BASE"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1.4
                    }

                    Row {
                        spacing: 8

                        Repeater {
                            model: [ { "id": "dark", "label": "Dark" }, { "id": "light", "label": "Light" } ]

                            delegate: Rectangle {
                                id: baseChip

                                required property var modelData
                                required property int index

                                readonly property bool on: Colorway.custom.base === baseChip.modelData.id

                                width: 104
                                height: 36
                                radius: 11
                                color: baseChip.on
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                    : (baseHover.hovered
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.09)
                                        : Theme.chip)
                                border.width: 1
                                border.color: baseChip.on ? Theme.accent : Theme.line

                                Behavior on color { ColorAnimation { duration: 110 } }

                                HoverHandler { id: baseHover }

                                Text {
                                    anchors.centerIn: parent
                                    text: baseChip.modelData.label
                                    color: baseChip.on ? Theme.accent : Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: baseChip.on
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Colorway.applyCustom(baseChip.modelData.id, Colorway.custom.accent)
                                }
                            }
                        }
                    }

                    Text {
                        text: "ACCENT"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1.4
                    }

                    Flow {
                        width: customCol.width
                        spacing: 8

                        Repeater {
                            model: Colorway.accentSwatches

                            delegate: Rectangle {
                                id: swatch

                                required property var modelData

                                readonly property bool on: String(Colorway.custom.accent).toLowerCase()
                                    === String(swatch.modelData).toLowerCase()

                                width: 44
                                height: 32
                                radius: 9
                                color: swatch.modelData
                                border.width: swatch.on ? 2.5 : 1
                                border.color: swatch.on ? Theme.fg : Theme.line
                                scale: swatchHover.hovered ? 1.06 : 1

                                Behavior on scale {
                                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                }

                                HoverHandler { id: swatchHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Colorway.applyCustom(Colorway.custom.base, swatch.modelData)
                                }
                            }
                        }
                    }

                    // live preview strip
                    Rectangle {
                        width: customCol.width
                        height: 56
                        radius: 12
                        color: Colorway.customTokens().bg
                        border.width: 1
                        border.color: Theme.line

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Repeater {
                                model: ["pill", "card", "accent"]

                                delegate: Rectangle {
                                    required property var modelData
                                    width: 76
                                    height: 32
                                    radius: 10
                                    color: modelData === "pill"
                                        ? Colorway.customTokens().chip
                                        : (modelData === "card"
                                            ? Colorway.customTokens().cardTop
                                            : Colorway.customTokens().accent)
                                    border.width: 1
                                    border.color: Theme.line

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: modelData === "accent"
                                            ? Colorway.customTokens().on
                                            : Colorway.customTokens().fg
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: 11
                        color: backHover.hovered
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            : "transparent"

                        HoverHandler { id: backHover }

                        Text {
                            anchors.centerIn: parent
                            text: "‹  back to presets"
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: 11
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.page = "list"
                                root.selected = root.currentRowIndex()
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.line
                }

                RowLayout {
                    width: parent.width
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "applies live · 1–9 quick pick · window borders + kitty follow"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                    Text {
                        text: Colorway.currentLabel
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }
        }
    }
}
