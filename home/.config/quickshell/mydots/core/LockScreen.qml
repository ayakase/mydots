// LockScreen.qml — session lock (WlSessionLock + PAM).
// Visuals intentionally mirror the SDDM theme "Nocturne"
// (/usr/share/sddm/themes/nocturne/Main.qml) so the login screen and the
// in-session lock screen look identical: left artwork + clock/date, right
// sign-in panel. All dimensions derive from a 1920×1200 logical canvas.
// PAM xác thực bằng mật khẩu user; thoát khẩn cấp: qs ipc call lock deactivate
// (hoặc kill quickshell — compositor sẽ tự mở khoá khi client chết).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "."

Scope {
    id: root

    property bool locked: false
    property string errorText: ""
    property bool busy: false
    property int refocusTick: 0

    // ── tokens (keep in sync with /usr/share/sddm/themes/nocturne/Main.qml) ──
    readonly property color panelTop: "#12121c"
    readonly property color panelBg: "#0f0f17"
    readonly property color panelBottom: "#0a0a11"
    readonly property color fg: "#e6e9f5"
    readonly property color muted: "#7f849c"
    readonly property color accent: "#c6a0f6"
    readonly property color accentSoft: "#8cc6a0f6"
    readonly property color red: "#ed8796"
    readonly property color fieldFill: "#0fffffff"
    readonly property color fieldFillFocus: "#16ffffff"
    readonly property color fieldLine: "#1affffff"
    readonly property color fieldLineFocus: "#8cc6a0f6"
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property string lockUser: "lunaprism"

    function enDate(d) {
        const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        const months = ["January", "February", "March", "April", "May", "June",
                        "July", "August", "September", "October", "November", "December"]
        return days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()] + " " + d.getFullYear()
    }

    function activate() {
        root.locked = true
    }
    function deactivate() {
        root.locked = false
    }

    function runPower(action) {
        if (powerProc.running)
            return
        powerProc.command = ["systemctl", action]
        powerProc.running = true
    }

    IpcHandler {
        target: "lock"
        function activate() { root.activate() }
        function deactivate() { root.deactivate() }
        function toggle() { root.locked = !root.locked }
    }

    Process {
        id: powerProc
        command: []
    }

    PamContext {
        id: pam

        user: root.lockUser
        config: "login"

        onCompleted: function(result) {
            root.busy = false
            if (result === PamResult.Success) {
                root.errorText = ""
                root.locked = false
            } else {
                root.errorText = "Wrong password"
                root.refocusTick++
            }
        }

        onError: function(e) {
            root.busy = false
            root.errorText = "PAM: " + PamError.toString(e)
            root.refocusTick++
        }
    }

    WlSessionLock {
        id: lock

        locked: root.locked

        onLockedChanged: {
            if (lock.locked) {
                root.errorText = ""
                root.busy = false
                pam.start()
            } else {
                pam.abort()
            }
        }

        surface: Component {
            WlSessionLockSurface {
                id: surf

                readonly property real s: Math.min(width / 1920, height / 1200)
                function px(v) { return v * surf.s }

                // click blank area anywhere to bring focus back to the field
                MouseArea {
                    anchors.fill: parent
                    onClicked: pass.forceActiveFocus()
                }

                // ── left pane: artwork + clock/date ─────────────────────
                Item {
                    id: leftPane

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: surf.width - panel.width

                    Image {
                        id: art
                        anchors.fill: parent
                        source: "file:///usr/share/sddm/themes/nocturne/background.jpg"
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: false
                        smooth: true
                        mipmap: true
                    }

                    // bottom scrim so the clock/date stay legible on any artwork
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: parent.height * 0.42
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: "#b306060c" }
                        }
                    }

                    // right-edge blend into the sign-in panel
                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: parent.width * 0.24
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: root.panelBg }
                        }
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: surf.px(54)
                        anchors.bottomMargin: surf.px(46)
                        spacing: surf.px(2)

                        Text {
                            text: Qt.formatDateTime(clock.date, "hh:mm")
                            color: "#f4f2fb"
                            font.family: root.fontFamily
                            font.pixelSize: surf.px(86)
                            font.weight: Font.Medium
                            font.letterSpacing: surf.px(1)
                        }

                        Text {
                            text: root.enDate(clock.date)
                            color: "#f4f2fb"
                            opacity: 0.72
                            font.family: root.fontFamily
                            font.pixelSize: surf.px(15)
                            font.letterSpacing: surf.px(0.4)
                        }
                    }
                }

                // ── right pane: sign-in form ────────────────────────────
                Rectangle {
                    id: panel

                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(surf.px(440), surf.width * 0.30)

                    gradient: Gradient {
                        GradientStop { position: 0.0; color: root.panelTop }
                        GradientStop { position: 0.55; color: root.panelBg }
                        GradientStop { position: 1.0; color: root.panelBottom }
                    }

                    // hairline seam between artwork and panel
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.14)
                    }

                    // faint ring behind the form
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(panel.width, panel.height) * 0.82
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.05)
                    }

                    Column {
                        id: form
                        anchors.centerIn: parent
                        width: Math.min(surf.px(340), panel.width - surf.px(88))
                        spacing: 0

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: surf.px(32)
                            height: surf.px(3)
                            radius: surf.px(1.5)
                            color: root.accent
                            opacity: 0.9
                        }

                        Item { width: 1; height: surf.px(22) }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: surf.px(64)
                            height: surf.px(64)
                            radius: surf.px(32)
                            color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.10)
                            border.width: 1
                            border.color: Qt.rgba(198 / 255, 160 / 255, 246 / 255, 0.38)

                            Text {
                                anchors.centerIn: parent
                                text: root.lockUser.length > 0 ? root.lockUser.charAt(0).toUpperCase() : "?"
                                color: root.accent
                                font.family: root.fontFamily
                                font.pixelSize: surf.px(24)
                                font.weight: Font.DemiBold
                            }
                        }

                        Item { width: 1; height: surf.px(14) }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.lockUser
                            color: root.fg
                            font.family: root.fontFamily
                            font.pixelSize: surf.px(16)
                            font.weight: Font.Medium
                            font.letterSpacing: surf.px(0.4)
                        }

                        Item { width: 1; height: surf.px(5) }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Enter your password to continue"
                            color: root.muted
                            font.family: root.fontFamily
                            font.pixelSize: surf.px(12)
                            font.letterSpacing: surf.px(0.2)
                        }

                        Item { width: 1; height: surf.px(26) }

                        Rectangle {
                            id: field
                            width: parent.width
                            height: surf.px(48)
                            radius: surf.px(14)
                            color: pass.activeFocus ? root.fieldFillFocus : root.fieldFill
                            border.width: 1
                            border.color: pass.activeFocus ? root.fieldLineFocus : root.fieldLine

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            TextInput {
                                id: pass

                                anchors.fill: parent
                                anchors.leftMargin: surf.px(16)
                                anchors.rightMargin: surf.px(16)
                                horizontalAlignment: TextInput.AlignLeft
                                verticalAlignment: TextInput.AlignVCenter
                                color: root.fg
                                font.family: root.fontFamily
                                font.pixelSize: surf.px(14)
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                readOnly: root.busy
                                selectionColor: root.accentSoft
                                selectedTextColor: root.panelBg
                                focus: root.locked
                                clip: true

                                cursorDelegate: Rectangle {
                                    width: surf.px(2)
                                    height: surf.px(18)
                                    radius: surf.px(1)
                                    color: root.accent
                                    visible: pass.cursorVisible
                                }

                                onAccepted: {
                                    if (pass.text.length === 0 || root.busy)
                                        return
                                    root.busy = true
                                    root.errorText = ""
                                    pam.respond(pass.text)
                                    pass.text = ""
                                }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: pass.activeFocus ? surf.px(24) : surf.px(16)
                                anchors.verticalCenter: parent.verticalCenter
                                visible: pass.text.length === 0
                                text: root.busy ? "Checking…" : "Password"
                                color: root.muted
                                font.family: root.fontFamily
                                font.pixelSize: surf.px(14)
                                font.letterSpacing: surf.px(0.3)
                            }
                        }

                        Item { width: 1; height: surf.px(10) }

                        Text {
                            width: parent.width
                            height: surf.px(16)
                            horizontalAlignment: Text.AlignLeft
                            text: root.errorText
                            color: root.red
                            font.family: root.fontFamily
                            font.pixelSize: surf.px(12)
                            opacity: root.errorText.length > 0 ? 1 : 0
                        }
                    }

                    // ── power actions (icon buttons) ────────────────────
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: surf.px(36)
                        spacing: surf.px(10)

                        Rectangle {
                            id: btnSuspend
                            property bool hovered: maSuspend.containsMouse
                            width: surf.px(40)
                            height: width
                            radius: width / 2
                            color: hovered ? "#12ffffff" : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf186"
                                color: btnSuspend.hovered ? root.accent : root.muted
                                font.family: root.fontFamily
                                font.pixelSize: surf.px(20)
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: maSuspend
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runPower("suspend")
                            }
                        }

                        Rectangle {
                            id: btnReboot
                            property bool hovered: maReboot.containsMouse
                            width: surf.px(40)
                            height: width
                            radius: width / 2
                            color: hovered ? "#12ffffff" : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf021"
                                color: btnReboot.hovered ? root.accent : root.muted
                                font.family: root.fontFamily
                                font.pixelSize: surf.px(20)
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: maReboot
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runPower("reboot")
                            }
                        }

                        Rectangle {
                            id: btnPower
                            property bool hovered: maPower.containsMouse
                            width: surf.px(40)
                            height: width
                            radius: width / 2
                            color: hovered ? "#12ffffff" : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf011"
                                color: btnPower.hovered ? root.accent : root.muted
                                font.family: root.fontFamily
                                font.pixelSize: surf.px(20)
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }

                            MouseArea {
                                id: maPower
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runPower("poweroff")
                            }
                        }
                    }
                }

                SystemClock {
                    id: clock
                    precision: SystemClock.Minutes
                }

                Connections {
                    target: lock

                    function onLockedChanged() {
                        if (lock.locked) {
                            pass.text = ""
                            pass.forceActiveFocus()
                        }
                    }
                }

                Connections {
                    target: root

                    function onRefocusTickChanged() {
                        pass.forceActiveFocus()
                    }
                }
            }
        }
    }
}
