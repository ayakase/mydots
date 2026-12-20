import QtQuick
import QtQuick.Layouts
import ".."
import "."

// PowerPanel.qml — the three power profiles, click to switch.
Item {
    id: root

    property var widget

    readonly property var labels: ({
        "saver": "Power saver",
        "balanced": "Balanced",
        "performance": "Performance"
    })
    readonly property var notes: ({
        "saver": "low clocks, quiet fans",
        "balanced": "adaptive, everyday",
        "performance": "full clocks, loud fans"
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
            sub: "platform mode"
            meta: root.widget ? root.widget.current : ""
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        Repeater {
            model: root.widget ? root.widget.modes : []

            Rectangle {
                required property var modelData

                readonly property bool active: root.isActive(modelData)

                width: body.width
                height: 44
                radius: 10
                color: active ? Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.12)
                     : (modeHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                border.width: active ? 1 : 0
                border.color: Theme.accentSoft

                HoverHandler {
                    id: modeHover
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: modelData.icon
                        color: active ? Theme.accent : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 16
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: root.labels[modelData.key] || modelData.key
                            color: active ? Theme.fg : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 12
                            font.bold: active
                        }
                        Text {
                            text: root.notes[modelData.key] || ""
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 10
                        }
                    }

                    Text {
                        visible: active
                        text: "󰄬"
                        color: Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 14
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
