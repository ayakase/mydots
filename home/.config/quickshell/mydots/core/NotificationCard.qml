// NotificationCard.qml — one popup card with its own enter/exit lifecycle.
//
// The wrapper height follows the SurfaceState progress, so a dismissed card
// fades/slides out and collapses while the cards below glide up smoothly
// instead of the deck snapping when the model row is removed.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

Item {
    id: card

    property int uid: 0
    property string summary: ""
    property string body: ""
    property string appName: ""
    property string appIcon: ""
    property bool critical: false
    property int timeout: 6000
    property bool closing: false

    readonly property real baseHeight: card.body !== "" ? 76 : 52
    readonly property real gap: 8
    readonly property string icon: card.appIcon

    signal dismissRequested(int uid)
    signal finished(int uid)

    // wrapper height includes the deck gap so removing the row at the end of
    // the collapse does not leave an 8px jump behind
    height: (card.baseHeight + card.gap) * life.progress

    SurfaceState {
        id: life
        openDuration: Motion.normal
        closeDuration: Motion.fast
        openEasing: Motion.enter
        closeEasing: Motion.exit
        onClosed: Qt.callLater(card.finished, card.uid)
    }

    Component.onCompleted: {
        if (card.closing) Qt.callLater(card.finished, card.uid)
        else life.show()
    }

    onClosingChanged: if (card.closing) life.hide()

    HoverHandler {
        id: hover
        enabled: !card.closing
    }

    Timer {
        interval: card.timeout
        running: !hover.hovered && !card.closing && life.open
        onTriggered: card.dismissRequested(card.uid)
    }

    Rectangle {
        id: surface

        width: parent.width
        height: card.baseHeight
        y: 0
        radius: 14
        color: Theme.bg
        border.width: 1
        border.color: card.critical ? Theme.red : Theme.line

        // slide in from / back out to the right edge while fading
        opacity: life.progress
        x: (1 - life.progress) * 20

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: card.dismissRequested(card.uid)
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
                    text: card.summary !== "" ? card.summary : card.appName
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    Layout.fillWidth: true
                    text: card.body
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
                    onClicked: card.dismissRequested(card.uid)
                }
            }
        }
    }
}
