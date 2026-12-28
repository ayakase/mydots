// SpecsPlaceholder.qml — static preview for SpecsGroup (no polling).
import QtQuick
import QtQuick.Layouts
import "../../../../core"

RowLayout {
    spacing: 10

    RowLayout {
        spacing: 3
        Text { text: "󰂄"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "100%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    }
    RowLayout {
        spacing: 3
        Text { text: "󰍛"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "18%"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    }
    RowLayout {
        spacing: 3
        Text { text: "󰘚"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "9.8G"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    }
    RowLayout {
        spacing: 2
        Text { text: "󰔏"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "68"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "/"; color: Theme.muted; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "52"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "/"; color: Theme.muted; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "61"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "°C"; color: Theme.muted; font.family: Theme.font; font.pixelSize: 12 }
    }
    RowLayout {
        spacing: 3
        Text { text: "󰈐"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: "2100/2200 RPM"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 12 }
    }
}
