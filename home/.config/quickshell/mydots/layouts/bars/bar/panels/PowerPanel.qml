import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// PowerPanel.qml — three side-by-side profile cards.
Item {
    id: root

    property var widget

    readonly property var labels: ({
        "saver": "Power saver",
        "balanced": "Balanced",
        "performance": "Performance"
    })
    readonly property var tints: ({
        "saver": Theme.green,
        "balanced": Theme.teal,
        "performance": Theme.red
    })

    function isActive(mode) {
        return root.widget && root.widget.current === mode.profile
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰾆"
            title: "Power profile"
            sub: "click a mode"
            meta: root.widget ? root.widget.current : ""
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        RowLayout {
            width: parent.width
            spacing: 8

            Repeater {
                model: root.widget ? root.widget.modes : []

                Rectangle {
                    required property var modelData

                    readonly property bool active: root.isActive(modelData)
                    readonly property color tint: root.tints[modelData.key] || Theme.accent

                    Layout.fillWidth: true
                    height: 112
                    radius: 12
                    color: active ? Qt.rgba(tint.r, tint.g, tint.b, 0.16)
                         : (cardHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : Theme.chip)
                    border.width: active ? 1 : 0
                    border.color: Qt.rgba(tint.r, tint.g, tint.b, 0.65)

                    Behavior on color {
                        ColorAnimation { duration: Motion.dur(Motion.fast) }
                    }

                    HoverHandler {
                        id: cardHover
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.icon
                            color: modelData.key === root.widget.current ? tint : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 30
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.labels[modelData.key] || modelData.key
                            color: active ? Theme.fg : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: active
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: active
                            text: "active"
                            color: tint
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.widget.setProfile(modelData.key)
                    }
                }
            }
        }
    }
}
