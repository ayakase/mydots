import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// MailPanel.qml — recent mail from every configured Gmail account, merged
// into one quick view. OTP codes are highlighted and copy with one click.
Item {
    id: root

    property string panelId: ""
    property string filter: ""
    property string copiedKey: ""

    readonly property int maxListHeight: 430

    readonly property var filtered: {
        const out = []
        const list = MailState.items || []
        for (let i = 0; i < list.length; ++i) {
            const it = list[i]
            if (!it) continue
            if (root.filter !== "" && it.account !== root.filter) continue
            out.push(it)
        }
        return out
    }

    readonly property var problems: {
        const out = []
        const list = MailState.accounts || []
        for (let i = 0; i < list.length; ++i) {
            const a = list[i]
            if (!a) continue
            if (a.status === "auth_error" || a.status === "error" || a.error !== "")
                out.push(a)
        }
        return out
    }

    function accountColor(email) {
        const list = MailState.accounts || []
        const palette = [Theme.teal, Theme.accent, Theme.yellow, Theme.green]
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].email === email)
                return palette[i % palette.length] || Theme.teal
        }
        return Theme.teal
    }

    function accountLabel(email) {
        const list = MailState.accounts || []
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].email === email)
                return list[i].label || email
        }
        return email
    }

    function timeText(ts) {
        const d = new Date(Number(ts) * 1000)
        const now = new Date()
        const hm = Qt.formatDateTime(d, "hh:mm")
        if (d.toDateString() === now.toDateString()) return hm
        const y = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return "Yesterday " + hm
        return Qt.formatDateTime(d, "dd/MM") + " " + hm
    }

    function copyOtp(item) {
        if (!item || !item.otp) return
        MailState.copyText(item.otp)
        root.copiedKey = String(item.id)
        copiedTimer.restart()
    }

    function syncOpen() {
        if (root.panelId === "" || Panels.active !== root.panelId) return
        if (MailState.fresh > 0) MailState.markSeen()
        else MailState.refresh()
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Connections {
        target: Panels
        function onActiveChanged() { root.syncOpen() }
    }
    Component.onCompleted: root.syncOpen()

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copiedKey = ""
    }

    Column {
        id: body
        width: parent.width
        spacing: 10

        PanelHeader {
            width: parent.width
            icon: "󰇮"
            title: "Mail"
            sub: !MailState.ready
                ? "starting…"
                : (MailState.configured === 0
                    ? "no accounts configured"
                    : MailState.unread + " unread · " + MailState.total + " recent")
            meta: MailState.updatedAt > 0
                ? "updated " + Qt.formatDateTime(
                    new Date(MailState.updatedAt * 1000), "hh:mm")
                : ""
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // ── account filter chips ───────────────────────────────────────
        RowLayout {
            width: parent.width
            spacing: 5

            Rectangle {
                readonly property bool active: root.filter === ""

                Layout.preferredWidth: allChip.implicitWidth + 16
                Layout.preferredHeight: 24
                radius: 8
                color: active ? Theme.alpha(Theme.accent, 0.22)
                    : (allHover.hovered ? Theme.alpha(Theme.fg, 0.09)
                        : Theme.alpha(Theme.fg, 0.045))
                border.width: 1
                border.color: active ? Theme.alpha(Theme.accent, 0.55) : Theme.line

                Row {
                    id: allChip
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: "All"
                        color: parent.parent.active ? Theme.accent : Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.bold: parent.parent.active
                    }
                    Text {
                        visible: MailState.unread > 0
                        text: String(MailState.unread)
                        color: parent.parent.active ? Theme.accent : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
                HoverHandler { id: allHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.filter = ""
                }
            }

            Repeater {
                model: MailState.accounts

                delegate: Rectangle {
                    id: acctChip

                    required property var modelData
                    readonly property bool active: root.filter === acctChip.modelData.email
                    readonly property color hue: root.accountColor(acctChip.modelData.email)

                    Layout.preferredWidth: acctChipRow.implicitWidth + 16
                    Layout.preferredHeight: 24
                    radius: 8
                    color: active ? Theme.alpha(hue, 0.22)
                        : (acctHover.hovered ? Theme.alpha(Theme.fg, 0.09)
                            : Theme.alpha(Theme.fg, 0.045))
                    border.width: 1
                    border.color: active ? Theme.alpha(hue, 0.6) : Theme.line

                    Row {
                        id: acctChipRow
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 5
                            height: 5
                            radius: 3
                            color: acctChip.hue
                        }
                        Text {
                            text: acctChip.modelData.label || acctChip.modelData.email
                            color: acctChip.active ? acctChip.hue : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: acctChip.active
                        }
                        Text {
                            visible: Number(acctChip.modelData.unread) > 0
                            text: String(acctChip.modelData.unread || 0)
                            color: acctChip.active ? acctChip.hue : Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                    HoverHandler { id: acctHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.filter = root.filter === acctChip.modelData.email
                                ? "" : acctChip.modelData.email
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }

        // ── account error banner ───────────────────────────────────────
        Repeater {
            model: root.problems

            delegate: Rectangle {
                required property var modelData

                width: body.width
                height: problemText.implicitHeight + 12
                radius: 8
                color: modelData.status === "offline"
                    ? Theme.alpha(Theme.yellow, 0.10)
                    : Theme.alpha(Theme.red, 0.12)
                border.width: 1
                border.color: modelData.status === "offline"
                    ? Theme.alpha(Theme.yellow, 0.35)
                    : Theme.alpha(Theme.red, 0.4)

                Text {
                    id: problemText
                    x: 9
                    y: 6
                    width: parent.width - 18
                    text: (modelData.label || modelData.email) + ": "
                        + (modelData.error || modelData.status)
                    color: modelData.status === "offline" ? Theme.yellow : Theme.red
                    font.family: Theme.font
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
            }
        }

        // ── recent mail list ───────────────────────────────────────────
        Rectangle {
            id: listPane

            width: parent.width
            height: root.filtered.length === 0 ? 76
                : Math.min(root.maxListHeight, listCol.implicitHeight + 12)
            radius: 14
            color: Theme.alpha(Theme.bg, 0.56)
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.08)
            clip: true

            Flickable {
                id: flick

                anchors.fill: parent
                visible: root.filtered.length > 0
                contentWidth: width
                contentHeight: listCol.implicitHeight + 12
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        if (flick.contentHeight <= flick.height) return
                        const maxY = flick.contentHeight - flick.height
                        flick.contentY = Math.max(0, Math.min(maxY,
                            flick.contentY - event.angleDelta.y * 0.4))
                        event.accepted = true
                    }
                }

                Column {
                    id: listCol

                    x: 6
                    y: 6
                    width: flick.width - 12
                    spacing: 4

                    Repeater {
                        model: root.filtered

                        delegate: Rectangle {
                            id: rowCard

                            required property var modelData

                            readonly property bool copied: root.copiedKey === String(rowCard.modelData.id)
                            readonly property bool hasOtp: (rowCard.modelData.otp || "") !== ""
                            readonly property color hue: root.accountColor(rowCard.modelData.account)

                            width: listCol.width
                            height: rowContent.implicitHeight + 14
                            radius: 10
                            color: mailHover.hovered
                                ? Theme.alpha(Theme.fg, 0.075)
                                : (rowCard.modelData.fresh
                                    ? Theme.alpha(Theme.teal, 0.07)
                                    : Theme.alpha(Theme.fg, 0.03))
                            border.width: 1
                            border.color: rowCard.modelData.fresh
                                ? Theme.alpha(Theme.teal, 0.35) : Theme.line

                            HoverHandler { id: mailHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MailState.openItem(rowCard.modelData.id)
                            }

                            Column {
                                id: rowContent

                                x: 9
                                y: 7
                                width: parent.width - 18
                                spacing: 3

                                RowLayout {
                                    width: parent.width
                                    spacing: 5

                                    Rectangle {
                                        Layout.alignment: Qt.AlignVCenter
                                        width: 5
                                        height: 5
                                        radius: 3
                                        color: rowCard.modelData.unread
                                            ? rowCard.hue : "transparent"
                                        border.width: rowCard.modelData.unread ? 0 : 1
                                        border.color: Theme.alpha(Theme.fg, 0.18)
                                    }

                                    Rectangle {
                                        visible: root.filter === ""
                                        Layout.alignment: Qt.AlignVCenter
                                        width: senderAcct.implicitWidth + 8
                                        height: 15
                                        radius: 5
                                        color: Theme.alpha(rowCard.hue, 0.15)

                                        Text {
                                            id: senderAcct
                                            anchors.centerIn: parent
                                            text: rowCard.modelData.label
                                                || root.accountLabel(rowCard.modelData.account)
                                            color: rowCard.hue
                                            font.family: Theme.font
                                            font.pixelSize: 8
                                            font.bold: true
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        text: rowCard.modelData.sender_name
                                            || rowCard.modelData.sender || "(unknown sender)"
                                        color: rowCard.modelData.unread ? Theme.fg : Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: rowCard.modelData.unread
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: root.timeText(rowCard.modelData.received_at)
                                        color: Theme.dim
                                        font.family: Theme.font
                                        font.pixelSize: 9
                                    }

                                    Rectangle {
                                        visible: rowCard.modelData.unread
                                        Layout.alignment: Qt.AlignVCenter
                                        width: 20
                                        height: 20
                                        radius: 6
                                        color: checkHover.hovered
                                            ? Theme.alpha(Theme.teal, 0.22) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✓"
                                            color: checkHover.hovered ? Theme.teal : Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler {
                                            id: checkHover
                                            cursorShape: Qt.PointingHandCursor
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                if (MailState.actingId === "")
                                                    MailState.markRead(rowCard.modelData.id)
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.alignment: Qt.AlignVCenter
                                        width: 20
                                        height: 20
                                        radius: 6
                                        color: openHover.hovered
                                            ? Theme.alpha(Theme.accent, 0.22) : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "↗"
                                            color: openHover.hovered ? Theme.accent : Theme.dim
                                            font.family: Theme.font
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler {
                                            id: openHover
                                            cursorShape: Qt.PointingHandCursor
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: (mouse) => {
                                                mouse.accepted = true
                                                MailState.openItem(rowCard.modelData.id)
                                            }
                                        }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: rowCard.modelData.subject || "(no subject)"
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 11
                                    font.bold: rowCard.modelData.unread || rowCard.modelData.fresh
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    text: rowCard.modelData.snippet || ""
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    lineHeight: 1.05
                                    textFormat: Text.PlainText
                                }

                                Rectangle {
                                    visible: rowCard.hasOtp
                                    width: parent.width
                                    height: 26
                                    radius: 7
                                    color: rowCard.copied
                                        ? Theme.alpha(Theme.teal, 0.20)
                                        : Theme.alpha(Theme.yellow, 0.13)
                                    border.width: 1
                                    border.color: rowCard.copied
                                        ? Theme.alpha(Theme.teal, 0.6)
                                        : Theme.alpha(Theme.yellow, 0.35)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true
                                            root.copyOtp(rowCard.modelData)
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            text: rowCard.copied ? "COPIED" : "OTP"
                                            color: rowCard.copied ? Theme.teal : Theme.yellow
                                            font.family: Theme.font
                                            font.pixelSize: 8
                                            font.bold: true
                                        }
                                        Text {
                                            text: rowCard.modelData.otp || ""
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: rowCard.copied ? "󰄬" : "copy"
                                            color: rowCard.copied ? Theme.teal : Theme.muted
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.filtered.length === 0
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                text: !MailState.ready
                    ? "Starting mail sync…"
                    : (MailState.configured === 0
                        ? "No mail accounts configured"
                        : (root.filter !== ""
                            ? "No recent mail for this account"
                            : "No recent mail"))
                color: Theme.muted
                font.family: Theme.font
                font.pixelSize: 11
            }

            // slim scroll indicator when the list is scrollable
            Rectangle {
                visible: flick.visible && flick.contentHeight > flick.height
                anchors.right: parent.right
                anchors.rightMargin: 3
                y: 8
                width: 3
                height: Math.max(18,
                    (listPane.height - 16) * flick.height / Math.max(1, flick.contentHeight))
                radius: 2
                color: Theme.alpha(Theme.fg, 0.18)
                opacity: Math.max(0, Math.min(1,
                    (flick.contentY / Math.max(1, flick.contentHeight - flick.height))))
            }
        }

        Text {
            width: parent.width
            visible: MailState.ready && MailState.configured > 0
            text: "Click a mail to open in Gmail · ✓ marks read · OTP bar copies the code"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 9
            elide: Text.ElideRight
        }
    }
}
