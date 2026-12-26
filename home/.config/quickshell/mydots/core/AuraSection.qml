// AuraSection.qml — ASUS Aura keyboard lighting section for the Super+U Color tab.
import QtQuick
import QtQuick.Layouts
import "."

Column {
    id: root

    property bool active: false
    property int controlIndex: 0

    readonly property var controls: {
        if (!Aura.available) return []
        const out = ["auraMode"]
        if (Aura.usesColour) out.push("auraColour")
        if (Aura.usesColour2) out.push("auraColour2")
        if (Aura.usesSpeed) out.push("auraSpeed")
        if (Aura.usesDirection) out.push("auraDirection")
        return out
    }
    readonly property string focusedId: root.active
        && root.controlIndex >= 0 && root.controlIndex < root.controls.length
        ? root.controls[root.controlIndex] : ""

    width: parent ? parent.width : implicitWidth
    spacing: 10
    visible: Aura.available

    signal focusRequested(string id)

    function clampControl() {
        const n = root.controls.length
        if (n <= 0) {
            root.controlIndex = 0
            return
        }
        root.controlIndex = Math.max(0, Math.min(n - 1, root.controlIndex))
    }

    function resetFocus() {
        root.controlIndex = 0
        root.clampControl()
    }

    function moveControl(delta) {
        const n = root.controls.length
        if (n <= 0) return
        root.controlIndex = ((root.controlIndex + delta) % n + n) % n
    }

    function setControl(id) {
        const i = root.controls.indexOf(id)
        root.controlIndex = i >= 0 ? i : 0
    }

    function focusAuraControl(id) {
        root.setControl(id)
        root.focusRequested(id)
    }

    function adjust(delta, mode) {
        const id = root.focusedId
        if (id === "auraMode") Aura.cycleMode(delta > 0 ? 1 : -1)
        else if (id === "auraColour") Aura.cycleColour(delta > 0 ? 1 : -1, false)
        else if (id === "auraColour2") Aura.cycleColour(delta > 0 ? 1 : -1, true)
        else if (id === "auraSpeed") Aura.cycleSpeed(delta > 0 ? 1 : -1)
        else if (id === "auraDirection") Aura.cycleDirection(delta > 0 ? 1 : -1)
    }

    function activate() {
        const id = root.focusedId
        if (id === "auraMode") Aura.cycleMode(1)
        else if (id === "auraColour") Aura.cycleColour(1, false)
        else if (id === "auraColour2") Aura.cycleColour(1, true)
        else if (id === "auraSpeed") Aura.cycleSpeed(1)
        else if (id === "auraDirection") Aura.cycleDirection(1)
    }

    Connections {
        target: Aura
        function onModeKeyChanged() { root.clampControl() }
    }

    // ── AURA ────────────────────────────────────────────────────────
    RowLayout {
        id: auraHead
        visible: Aura.available
        width: parent.width
        height: 14
        spacing: 8

        Text {
            text: "AURA"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.4
        }
        Item { Layout.fillWidth: true }
        Text {
            text: Aura.modeLabel
            color: Theme.accent
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }
    }

    Rectangle {
        visible: Aura.available
        width: parent.width
        height: visible ? auraCol.implicitHeight + 24 : 0
        radius: 14
        color: Theme.alpha(Theme.fg, 0.03)
        border.width: 1
        border.color: Theme.line

        Column {
            id: auraCol

            x: 12
            y: 12
            width: parent.width - 24
            spacing: 10

            Row {
                id: auraModeRow

                width: parent.width
                spacing: 6

                Repeater {
                    model: Aura.modes

                    delegate: OptionChip {
                        required property var modelData

                        width: (auraModeRow.width - 6 * Math.max(0, Aura.modes.length - 1))
                            / Math.max(1, Aura.modes.length)
                        label: modelData.label
                        on: Aura.mode === modelData.id
                        focused: root.focusedId === "auraMode" && on
                        onClicked: {
                            root.focusAuraControl("auraMode")
                            Aura.setMode(modelData.id)
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesColour
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Colour"
                        color: root.focusedId === "auraColour" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: String(Aura.colour1).toUpperCase()
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: Aura.swatches

                        delegate: Rectangle {
                            id: auraDot

                            required property var modelData

                            readonly property bool on: String(Aura.colour1).toLowerCase()
                                === String(auraDot.modelData).toLowerCase()
                            readonly property bool focused: root.focusedId === "auraColour"
                                && auraDot.on
                            readonly property bool hot: auraDot.focused
                                || auraDotMouse.containsMouse

                            width: 20
                            height: 20
                            radius: 6
                            color: auraDot.modelData
                            border.width: 1
                            border.color: auraDot.on ? Theme.fg : Theme.line

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: 9
                                visible: auraDot.on || auraDot.hot
                                color: "transparent"
                                border.width: auraDot.hot ? 1.5 : 1
                                border.color: auraDot.hot ? Theme.accent : Theme.accentSoft
                            }

                            MouseArea {
                                id: auraDotMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.focusAuraControl("auraColour")
                                    Aura.setColour(auraDot.modelData)
                                }
                            }
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesColour2
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Colour 2"
                        color: root.focusedId === "auraColour2" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: String(Aura.colour2).toUpperCase()
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: Aura.swatches2

                        delegate: Rectangle {
                            id: auraDot2

                            required property var modelData

                            readonly property bool on: String(Aura.colour2).toLowerCase()
                                === String(auraDot2.modelData).toLowerCase()
                            readonly property bool focused: root.focusedId === "auraColour2"
                                && auraDot2.on
                            readonly property bool hot: auraDot2.focused
                                || auraDot2Mouse.containsMouse

                            width: 20
                            height: 20
                            radius: 6
                            color: auraDot2.modelData
                            border.width: 1
                            border.color: auraDot2.on ? Theme.fg : Theme.line

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: 9
                                visible: auraDot2.on || auraDot2.hot
                                color: "transparent"
                                border.width: auraDot2.hot ? 1.5 : 1
                                border.color: auraDot2.hot ? Theme.accent : Theme.accentSoft
                            }

                            MouseArea {
                                id: auraDot2Mouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.focusAuraControl("auraColour2")
                                    Aura.setColour2(auraDot2.modelData)
                                }
                            }
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesSpeed
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Speed"
                        color: root.focusedId === "auraSpeed" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: Aura.speedLabel
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Row {
                    id: auraSpeedRow

                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: Aura.speedOptions

                        delegate: OptionChip {
                            required property var modelData

                            width: (auraSpeedRow.width
                                - 6 * Math.max(0, Aura.speedOptions.length - 1))
                                / Math.max(1, Aura.speedOptions.length)
                            label: modelData.label
                            on: Aura.speed === modelData.key
                            focused: root.focusedId === "auraSpeed" && on
                            onClicked: {
                                root.focusAuraControl("auraSpeed")
                                Aura.setSpeed(modelData.key)
                            }
                        }
                    }
                }
            }

            Column {
                visible: Aura.usesDirection
                width: parent.width
                spacing: 6

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Direction"
                        color: root.focusedId === "auraDirection" ? Theme.accent : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: Aura.directionLabel
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }

                Row {
                    id: auraDirRow

                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: Aura.directionOptions

                        delegate: OptionChip {
                            required property var modelData

                            width: (auraDirRow.width
                                - 6 * Math.max(0, Aura.directionOptions.length - 1))
                                / Math.max(1, Aura.directionOptions.length)
                            label: modelData.label
                            on: Aura.direction === modelData.key
                            focused: root.focusedId === "auraDirection" && on
                            onClicked: {
                                root.focusAuraControl("auraDirection")
                                Aura.setDirection(modelData.key)
                            }
                        }
                    }
                }
            }
        }
    }
}
