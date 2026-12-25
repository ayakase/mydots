import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "."

// OpenCodePanel.qml — OpenCode usage summary, Go allowance, budgets, top
// models and the last 7 UTC days. Sections without data are hidden.
Item {
    id: root

    property var widget

    readonly property var d: root.widget ? root.widget.data : ({})
    readonly property bool available: root.widget ? root.widget.available : false

    readonly property var go: root.d.go && typeof root.d.go === "object" ? root.d.go : null
    readonly property var goItems: {
        const out = []
        if (!root.go) return out
        const specs = [["rolling", "Rolling"], ["weekly", "Weekly"], ["monthly", "Monthly"]]
        for (let i = 0; i < specs.length; ++i) {
            const it = root.go[specs[i][0]]
            if (it && typeof it === "object" && it.percent !== undefined && it.percent !== null) {
                out.push({
                    key: specs[i][0],
                    label: specs[i][1],
                    percent: Math.max(0, Number(it.percent) || 0),
                    limited: !!it.limited,
                    resetsAt: it.resetsAt
                })
            }
        }
        return out
    }

    readonly property var budgetItems: {
        const out = []
        const list = root.d.budgets
        if (!Array.isArray(list)) return out
        for (let i = 0; i < list.length; ++i) {
            const b = list[i] || {}
            const limit = Number(b.limit) || 0
            const spent = Number(b.spent) || 0
            out.push({
                label: b.name || b.label || ("Budget " + (i + 1)),
                limit: limit,
                spent: spent,
                percent: limit > 0 ? spent / limit * 100 : 0,
                limited: !!b.limited,
                resetsAt: b.resetsAt,
                models: Array.isArray(b.models) ? b.models : []
            })
        }
        return out
    }

    readonly property var topModels: root.d.top_models || []
    readonly property var week: root.d.week || []
    readonly property real weekMax: {
        let max = 0
        for (let i = 0; i < root.week.length; ++i) {
            const cost = Number(root.week[i].cost) || 0
            if (cost > max) max = cost
        }
        return max
    }

    function money(value, digits) {
        if (value === undefined || value === null || isNaN(Number(value))) return "--"
        const d = digits === undefined ? 2 : digits
        return "$" + Number(value).toFixed(d)
    }

    function pctText(value) {
        const n = Number(value) || 0
        return (Math.abs(n - Math.round(n)) < 0.05 ? Math.round(n) : n.toFixed(1)) + "%"
    }

    function barColor(percent, limited) {
        if (limited || percent >= 90) return Theme.red
        if (percent >= 70) return Theme.yellow
        return Theme.accent
    }

    function resetText(ms) {
        if (ms === undefined || ms === null) return ""
        const target = Number(ms)
        if (isNaN(target) || target <= 0) return ""
        const diff = target - Date.now()
        if (diff <= 0) return "resets soon"
        const mins = Math.ceil(diff / 60000)
        if (mins < 60) return "in " + mins + "m"
        const hours = Math.floor(mins / 60)
        const remMin = mins % 60
        if (hours < 24) return "in " + hours + "h" + (remMin > 0 ? " " + remMin + "m" : "")
        const days = Math.floor(hours / 24)
        const remHours = hours % 24
        return "in " + days + "d" + (remHours > 0 ? " " + remHours + "h" : "")
    }

    function dayText(iso) {
        const s = String(iso || "")
        if (s.length >= 10) return s.slice(8, 10) + "/" + s.slice(5, 7)
        return s
    }

    function modelLabel(m) {
        if (!m) return ""
        const provider = m.provider || ""
        const model = m.model || "unknown"
        return provider ? provider + " / " + model : model
    }

    function modelsText(models) {
        if (!models || models.length === 0) return ""
        const parts = []
        for (let i = 0; i < models.length && i < 3; ++i) {
            const m = models[i] || {}
            parts.push((m.name || "?") + " " + root.money(m.spent))
        }
        if (models.length > 3) parts.push("+" + (models.length - 3))
        return parts.join(" · ")
    }

    width: parent ? parent.width : implicitWidth
    implicitHeight: body.implicitHeight

    Column {
        id: body
        width: parent.width
        spacing: 8

        PanelHeader {
            width: parent.width
            icon: "󰘦"
            title: "OpenCode"
            sub: root.available
                ? ((root.d.workspace && root.d.workspace.name) ? root.d.workspace.name : "usage & limits")
                : (root.d.error || "no data")
            meta: root.available ? "updated " + (root.d.updated || "--") : "N/A"
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.line
        }

        // ── Go allowance meters ────────────────────────────────────────
        Column {
            width: parent.width
            spacing: 6
            visible: root.available && root.goItems.length > 0

            Text {
                text: "Go allowance"
                color: Theme.teal
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }

            Repeater {
                model: root.goItems

                delegate: RowLayout {
                    required property var modelData
                    width: parent.width
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 58
                        text: modelData.label
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 8
                        radius: 4
                        color: Theme.chip

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, modelData.percent / 100))
                            height: parent.height
                            radius: 4
                            color: root.barColor(modelData.percent, modelData.limited)

                            Behavior on width {
                                NumberAnimation {
                                    duration: Motion.dur(Motion.slow)
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                    Text {
                        Layout.preferredWidth: 42
                        horizontalAlignment: Text.AlignRight
                        text: root.pctText(modelData.percent)
                        color: modelData.limited ? Theme.red : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 11
                        font.bold: true
                    }
                    Text {
                        Layout.preferredWidth: 78
                        horizontalAlignment: Text.AlignRight
                        text: root.resetText(modelData.resetsAt)
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // ── budgets (if the workspace has any) ─────────────────────────
        Column {
            width: parent.width
            spacing: 6
            visible: root.available && root.budgetItems.length > 0

            Text {
                text: "Budgets"
                color: Theme.teal
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }

            Repeater {
                model: root.budgetItems

                delegate: Column {
                    id: budget

                    required property var modelData
                    width: parent.width
                    spacing: 3

                    RowLayout {
                        width: parent.width
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: budget.modelData.label
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                        Text {
                            text: root.money(budget.modelData.spent) + " / "
                                + root.money(budget.modelData.limit)
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }
                    Rectangle {
                        width: parent.width
                        height: 7
                        radius: 3.5
                        color: Theme.chip

                        Rectangle {
                            width: parent.width * Math.max(0.0, Math.min(1, budget.modelData.percent / 100))
                            height: parent.height
                            radius: 3.5
                            color: root.barColor(budget.modelData.percent, budget.modelData.limited)
                        }
                    }
                    RowLayout {
                        width: parent.width
                        spacing: 8
                        visible: root.modelsText(budget.modelData.models) !== ""
                            || root.resetText(budget.modelData.resetsAt) !== ""

                        Text {
                            Layout.fillWidth: true
                            text: root.modelsText(budget.modelData.models)
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                        Text {
                            text: root.resetText(budget.modelData.resetsAt)
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                    }
                }
            }
        }

        // ── usage summary cards ────────────────────────────────────────
        Column {
            width: parent.width
            spacing: 6
            visible: root.available

            Text {
                text: "Usage"
                color: Theme.teal
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }

            Row {
                width: parent.width
                spacing: 8

                Repeater {
                    model: [
                        { label: "Today", value: root.d.today, req: root.d.today_requests },
                        { label: "This month", value: root.d.month, req: root.d.month_requests },
                        { label: "Last 30 days", value: root.d.d30, req: root.d.d30_requests }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: (parent.width - 16) / 3
                        height: 54
                        radius: 8
                        color: Theme.alpha(Theme.fg, 0.035)
                        border.width: 1
                        border.color: Theme.line

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 9
                            anchors.right: parent.right
                            anchors.rightMargin: 9
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: modelData.label
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                            Text {
                                text: root.money(modelData.value)
                                color: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 14
                                font.bold: true
                            }
                            Text {
                                text: (modelData.req === undefined || modelData.req === null
                                    ? "--" : modelData.req) + " req"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 9
                            }
                        }
                    }
                }
            }
        }

        // ── top models (90-day export) ─────────────────────────────────
        Column {
            width: parent.width
            spacing: 4
            visible: root.available && root.topModels.length > 0

            Text {
                text: "Top models · 90d"
                color: Theme.teal
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }

            Repeater {
                model: root.topModels

                delegate: RowLayout {
                    required property var modelData
                    width: parent.width
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.modelLabel(modelData)
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.preferredWidth: 60
                        horizontalAlignment: Text.AlignRight
                        text: root.money(modelData.cost)
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }
                    Text {
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        text: (modelData.requests || 0) + " req"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 9
                    }
                }
            }
        }

        // ── last 7 UTC days mini bar chart ─────────────────────────────
        Column {
            width: parent.width
            spacing: 6
            visible: root.available && root.week.length > 0

            Text {
                text: "Last 7 days (UTC)"
                color: Theme.teal
                font.family: Theme.font
                font.pixelSize: 12
                font.bold: true
            }

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.week

                    delegate: Item {
                        required property var modelData
                        width: (parent.width - 36) / 7
                        height: 66

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            text: modelData.today ? "today" : root.dayText(modelData.date)
                            color: modelData.today ? Theme.fg : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                        Item {
                            id: barArea
                            x: 0
                            y: 14
                            width: parent.width
                            height: 28

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: 16
                                height: {
                                    const cost = Number(modelData.cost) || 0
                                    return cost > 0 && root.weekMax > 0
                                        ? Math.max(3, Math.round(28 * cost / root.weekMax))
                                        : 2
                                }
                                radius: 3
                                color: Number(modelData.cost) > 0
                                    ? (modelData.today ? Theme.accent : Theme.teal)
                                    : Theme.alpha(Theme.fg, 0.16)
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 45
                            text: root.money(modelData.cost, 2)
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 56
                            text: (modelData.requests || 0) + " req"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: 8
                        }
                    }
                }
            }
        }
    }
}
