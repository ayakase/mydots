// LayoutPreview.qml — tiny mock-up of a launcher / power menu / menu card,
// drawn with the live palette tokens. Used by ShellMenu so the layout picker
// shows what each option actually looks like.
import QtQuick

Item {
    id: root

    // "launcher:dial", "launcher:grid", "launcher:list",
    // "power:tiles", "power:orb", "power:list",
    // "menu:solid", "menu:glass", "menu:petal"
    property string kind: ""

    implicitWidth: 118
    implicitHeight: 60

    readonly property string group: kind.split(":")[0] || ""
    readonly property string look: kind.split(":")[1] || ""

    // ── launcher ────────────────────────────────────────────────────────
    Rectangle {
        visible: root.group === "launcher" && root.look !== "dial"
        x: 14
        y: 2
        width: 90
        height: 8
        radius: 4
        color: Theme.alpha(Theme.fg, 0.10)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, 0.35)
    }

    // dial: a ring of app dots
    Repeater {
        model: root.kind === "launcher:dial" ? 10 : 0

        delegate: Rectangle {
            required property int index

            width: 8
            height: 8
            radius: 4
            color: Theme.alpha(Theme.accent, 0.62)
            x: 59 + Math.cos(index * Math.PI * 2 / 10 - Math.PI / 2) * 21 - 4
            y: 29 + Math.sin(index * Math.PI * 2 / 10 - Math.PI / 2) * 21 - 4
        }
    }
    Rectangle {
        visible: root.kind === "launcher:dial"
        x: 49
        y: 19
        width: 20
        height: 20
        radius: 10
        color: Theme.alpha(Theme.accent, 0.18)
        border.width: 1
        border.color: Theme.accent
    }
    Text {
        visible: root.kind === "launcher:dial"
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -1
        text: "❀"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: 9
    }

    // grid: 3×3 tiles
    Repeater {
        model: root.kind === "launcher:grid" ? 9 : 0

        delegate: Rectangle {
            required property int index

            width: 26
            height: 13
            radius: 4
            color: Theme.alpha(Theme.accent, index === 4 ? 0.30 : 0.14)
            border.width: index === 4 ? 1 : 0
            border.color: Theme.accent
            x: 20 + (index % 3) * 30
            y: 15 + Math.floor(index / 3) * 15
        }
    }

    // list: search + rows
    Repeater {
        model: root.kind === "launcher:list" ? 4 : 0

        delegate: Rectangle {
            required property int index

            width: 90
            height: 9
            radius: 4
            color: index === 0 ? Theme.alpha(Theme.accent, 0.20) : Theme.alpha(Theme.fg, 0.08)
            x: 14
            y: 15 + index * 11
        }
    }

    // ── power menu ──────────────────────────────────────────────────────
    Repeater {
        model: root.kind === "power:tiles" ? 4 : 0

        delegate: Item {
            required property int index

            x: 9 + index * 26
            y: 6
            width: 22
            height: 34

            Rectangle {
                width: 22
                height: 22
                radius: 7
                color: index === 0 ? Theme.alpha(Theme.accent, 0.30) : Theme.alpha(Theme.accent, 0.13)
                border.width: index === 0 ? 1 : 0
                border.color: Theme.accent
            }
            Rectangle {
                x: 3
                y: 27
                width: 16
                height: 3
                radius: 1.5
                color: Theme.alpha(Theme.fg, 0.22)
            }
        }
    }

    Repeater {
        model: root.kind === "power:orb" ? 4 : 0

        delegate: Item {
            required property int index

            x: 9 + index * 26
            y: 6
            width: 22
            height: 34

            Rectangle {
                width: 22
                height: 22
                radius: 11
                color: index === 0 ? Theme.alpha(Theme.accent, 0.30) : Theme.alpha(Theme.accent, 0.13)
                border.width: index === 0 ? 1.5 : 1
                border.color: index === 0 ? Theme.accent : Theme.alpha(Theme.fg, 0.18)
            }
            Rectangle {
                x: 3
                y: 27
                width: 16
                height: 3
                radius: 1.5
                color: Theme.alpha(Theme.fg, 0.22)
            }
        }
    }

    Repeater {
        model: root.kind === "power:list" ? 3 : 0

        delegate: Rectangle {
            required property int index

            x: 14
            y: 3 + index * 18
            width: 90
            height: 14
            radius: 7
            color: index === 0 ? Theme.alpha(Theme.accent, 0.22) : Theme.alpha(Theme.fg, 0.07)

            Rectangle {
                x: 7
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 3.5
                color: index === 0 ? Theme.accent : Theme.alpha(Theme.fg, 0.30)
            }
            Rectangle {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 4
                radius: 2
                color: Theme.alpha(Theme.fg, 0.22)
            }
        }
    }

    // ── clipboard / keys cards ──────────────────────────────────────────
    Rectangle {
        visible: root.group === "menu"
        x: 14
        y: 4
        width: 90
        height: 52
        radius: root.look === "petal" ? 16 : 11
        color: root.look === "petal"
            ? Theme.mix(Theme.cardTop, Theme.accent, 0.12)
            : Qt.rgba(Theme.cardBottom.r, Theme.cardBottom.g, Theme.cardBottom.b, 1)
        border.width: 1
        border.color: root.look === "glass"
            ? Theme.alpha(Theme.cardTop, 0.85)
            : (root.look === "petal" ? Theme.accentSoft : Theme.line)

        // glass gloss cap
        Rectangle {
            visible: root.look === "glass"
            x: 1
            y: 1
            width: parent.width - 2
            height: 22
            radius: 10
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.cardTop, 0.55) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }

        // petal marker
        Rectangle {
            visible: root.look === "petal"
            x: parent.width - 16
            y: 6
            width: 9
            height: 5
            radius: 2.5
            rotation: -24
            color: Theme.alpha(Theme.accent, 0.55)
        }

        // header line
        Rectangle {
            x: 8
            y: 8
            width: 26
            height: 4
            radius: 2
            color: Theme.accent
        }

        // rows
        Repeater {
            model: 3

            delegate: Rectangle {
                required property int index

                x: 8
                y: 20 + index * 9
                width: parent.width - 16
                height: 6
                radius: 3
                color: Theme.alpha(Theme.fg, 0.10)
            }
        }
    }
}
