import QtQuick
import Quickshell.Io
import "../../../../core"

// OpenRouter pill: số tháng này + số dư còn lại. Bấm vào thì MorphPanel phình
// viên thuốc này lên thành bảng chi tiết.
Text {
    id: w

    signal activated()

    property var data: ({})
    property string pillText: "󰚩 N/A"

    readonly property bool available: w.data.ok === true

    function money(value, digits) {
        const d = digits === undefined ? 2 : digits
        if (value === undefined || value === null || isNaN(Number(value))) return "--"
        return "$" + Number(value).toFixed(d)
    }

    function weekdayMax(days) {
        if (!days || days.length === 0) return 0
        let max = 0
        for (const day of days) max = Math.max(max, Number(day.usage) || 0)
        return max
    }

    text: w.pillText
    color: w.available ? Theme.fg : Theme.muted
    font.family: Theme.font
    font.pixelSize: 12
    verticalAlignment: Text.AlignVCenter

    Process {
        id: orProc
        command: ["python3", Qt.resolvedUrl("../../../../scripts/openrouter-panel.py").toString().replace("file://", "")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text)
                    w.data = payload
                    if (payload.ok) w.pillText = payload.pill
                    else w.pillText = "󰚩 N/A"
                } catch (e) {
                }
            }
        }
    }

    Timer {
        interval: 180000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!orProc.running) orProc.running = true
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: w.activated()
    }
}
