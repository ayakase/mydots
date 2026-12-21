// LockScreen.qml — session lock (WlSessionLock + PAM).
// PAM xác thực bằng mật khẩu user; thoát khẩn cấp: qs ipc call lock deactivate
// (hoặc kill quickshell — compositor sẽ tự mở khoá khi client chết).
import QtQuick
import QtQuick.Layouts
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

    function activate() {
        root.locked = true
    }
    function deactivate() {
        root.locked = false
    }

    IpcHandler {
        target: "lock"
        function activate() { root.activate() }
        function deactivate() { root.deactivate() }
        function toggle() { root.locked = !root.locked }
    }

    PamContext {
        id: pam

        user: "lunaprism"
        config: "login"

        onCompleted: function(result) {
            root.busy = false
            if (result === PamResult.Success) {
                root.errorText = ""
                root.locked = false
            } else {
                root.errorText = "Sai mật khẩu"
            }
        }

        onError: function(e) {
            root.busy = false
            root.errorText = "PAM: " + PamError.toString(e)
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

                Rectangle {
                    anchors.fill: parent
                    color: Theme.lockBg
                }

                Rectangle {
                    anchors.fill: parent
                    opacity: 0.5
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.lockTop }
                        GradientStop { position: 1.0; color: Theme.lockBottom }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: 320
                    spacing: 14

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "hh:mm")
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 64
                        font.bold: true
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clock.date, "dddd, dd/MM/yyyy")
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 14
                    }

                    Item { Layout.preferredHeight: 18 }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 44
                        radius: 14
                        color: Theme.chip
                        border.width: 1
                        border.color: pass.activeFocus ? Theme.accentSoft : Theme.line

                        TextInput {
                            id: pass

                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 14
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.on
                            focus: root.locked
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pass.text.length === 0
                            text: root.busy ? "Đang kiểm tra…" : "Mật khẩu…"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pixelSize: 14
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
                            target: pass

                            function onAccepted() {
                                if (pass.text.length === 0) return
                                root.busy = true
                                pam.respond(pass.text)
                                pass.text = ""
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.errorText
                        color: Theme.red
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                }

                SystemClock {
                    id: clock
                    precision: SystemClock.Minutes
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: pass.forceActiveFocus()
                }
            }
        }
    }
}
