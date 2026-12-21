// Notifications.qml — notification daemon + popup stack in Quickshell.
// Notification daemon: owns org.freedesktop.Notifications, draws the cards.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "."

Scope {
    id: root

    property var items: []
    property int counter: 0

    readonly property var targetScreen: {
        const fm = Hyprland.focusedMonitor
        const name = fm ? fm.name : ""
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function dismiss(uid) {
        root.items = root.items.filter(it => it.uid !== uid)
    }

    function push(n) {
        let list = root.items.slice()

        // giữ tối đa 5 card, cái cũ nhất rơi ra
        while (list.length >= 5) list.shift()

        list.push({
            uid: root.counter++,
            summary: n.summary || "",
            body: n.body || "",
            appName: n.appName || "",
            appIcon: n.appIcon || "",
            critical: n.urgency === 2,
            timeout: n.expireTimeout > 0 ? n.expireTimeout : 6000
        })
        root.items = list

        // giữ trong lịch sử của server (hiện chưa mở UI lịch sử)
        n.tracked = true
    }

    IpcHandler {
        target: "notifications"
        function count(): string { return String(root.items.length) }
        function clear() { root.items = [] }
    }

    NotificationServer {
        id: server

        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        actionsSupported: true
        actionIconsSupported: true

        onNotification: (n) => root.push(n)
    }

    PanelWindow {
        id: win

        visible: root.items.length > 0
        screen: root.targetScreen
        anchors {
            top: true
            right: true
        }
        margins.top: ShellLayout.barInset + 8
        margins.right: 8
        implicitWidth: 380
        implicitHeight: column.childrenRect.height
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Column {
            id: column

            width: parent.width
            spacing: 8

            Repeater {
                model: root.items

                delegate: Rectangle {
                    id: card

                    required property var modelData

                    readonly property bool critical: card.modelData.critical === true
                    readonly property string icon: card.modelData.appIcon

                    width: column.width
                    height: card.modelData.body !== "" ? 76 : 52
                    radius: 14
                    color: Theme.bg
                    border.width: 1
                    border.color: card.critical ? Theme.red : Theme.line

                    // fade in (không animate y: Column quản lý vị trí)
                    opacity: 0
                    Component.onCompleted: enter.start()

                    NumberAnimation {
                        id: enter
                        target: card
                        property: "opacity"
                        to: 1
                        duration: 160
                        easing.type: Easing.OutCubic
                    }

                    HoverHandler {
                        id: hover
                    }

                    Timer {
                        interval: card.modelData.timeout
                        running: !hover.hovered
                        onTriggered: root.dismiss(card.modelData.uid)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 10

                        Image {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            fillMode: Image.PreserveAspectFit
                            visible: card.icon !== ""
                            source: card.icon !== "" ? Quickshell.iconPath(card.icon) : ""
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: card.modelData.summary !== "" ? card.modelData.summary : card.modelData.appName
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                id: body

                                Layout.fillWidth: true
                                text: card.modelData.body
                                visible: text !== ""
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignTop
                            text: "󰅖"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 12

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.dismiss(card.modelData.uid)
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dismiss(card.modelData.uid)
                    }
                }
            }
        }
    }
}
