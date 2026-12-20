// shell.qml — entry point. Mỗi màn hình một instance của Bar, cộng thêm
// launcher / power menu / lock screen dùng chung một stack Quickshell.
import Quickshell
import QtQuick

ShellRoot {
    Variants {
        model: Quickshell.screens
        Bar {}
    }

    Launcher {}
    PowerMenu {}
    LockScreen {}
    Menu {}
    Notifications {}
}
