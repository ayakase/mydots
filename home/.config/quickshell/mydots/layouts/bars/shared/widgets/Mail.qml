import QtQuick
import QtQuick.Layouts
import "../../../../core"

// Mail — top-bar mail pill. Shows the count of fresh (not yet viewed) mails
// across all configured Gmail accounts; the icon turns yellow when one of
// them is an OTP. Clicking opens the MailPanel dropdown.
Item {
    id: w

    readonly property bool hasFresh: MailState.fresh > 0
    readonly property bool hasOtp: MailState.freshOtp > 0
    readonly property bool available: MailState.ready && MailState.configured > 0

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            text: "󰇮"
            color: w.hasOtp ? Theme.yellow
                : (w.hasFresh ? Theme.teal
                    : (w.available ? Theme.muted : Theme.dim))
            font.family: Theme.font
            font.pixelSize: 12
        }
        Text {
            visible: w.hasFresh
            text: MailState.fresh > 99 ? "99+" : String(MailState.fresh)
            color: w.hasOtp ? Theme.yellow : Theme.teal
            font.family: Theme.font
            font.pixelSize: 11
            font.bold: true
        }
    }
}
