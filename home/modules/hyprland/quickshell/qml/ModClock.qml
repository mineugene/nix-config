import QtQuick
import Quickshell

BarControl {
    implicitWidth: label.implicitWidth + Tokens.spacing.normal
    implicitHeight: Tokens.barHeight
    tip: Desktop.popup === "calendar" ? "" : Qt.formatDateTime(clock.date, "dddd, MMMM d · HH:mm")
    onLeftClicked: Desktop.toggle("calendar")

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Bar.shown ? parent.tint : Tokens.c.muted
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.fontSize + 1
        font.letterSpacing: 0.04 * (Tokens.fontSize + 1)
    }
}
