import QtQuick
import QtQuick.Layouts
import Quickshell

DesktopPopup {
    id: popup

    readonly property var locale: Qt.locale()
    readonly property date today: clock.date
    readonly property int first: locale.firstDayOfWeek % 7
    // Months away from the clock's month. The displayed date derives from this
    // offset, so at zero it tracks the clock's month.
    property int monthShift: 0
    readonly property date view: new Date(today.getFullYear(), today.getMonth() + popup.monthShift, 1)
    readonly property int viewOffset: (view.getDay() - popup.first + 7) % 7
    // The year grid holds five rows of three: ten years before the shown year
    // and four after it.
    readonly property int yearStart: view.getFullYear() - 10
    property string picking: ""

    name: "calendar"
    side: "center"

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // The clock is a shared singleton and ticks by the minute, so the seconds
    // come from a ticker that runs only while the popup is mapped.
    property date now: new Date()

    Timer {
        interval: 1000
        repeat: true
        running: popup.visible
        triggeredOnStart: true
        onTriggered: popup.now = new Date()
    }

    function seek(months) {
        popup.monthShift += months;
    }

    function pickMonth(month) {
        popup.monthShift += month - popup.view.getMonth();
        popup.picking = "";
    }

    function pickYear(year) {
        popup.monthShift += (year - popup.view.getFullYear()) * 12;
        popup.picking = "";
    }

    function isToday(day) {
        return day.getFullYear() === popup.today.getFullYear() && day.getMonth() === popup.today.getMonth() && day.getDate() === popup.today.getDate();
    }

    Connections {
        target: Desktop

        function onPopupChanged() {
            if (Desktop.popup !== "calendar") {
                popup.picking = "";
                popup.monthShift = 0;
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 0

        AudioControl {
            square: true
            visible: popup.picking === ""
            text: "\u{F104}"
            tip: "Previous month"
            onClicked: popup.seek(-1)
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: title.implicitHeight

            Row {
                id: title
                anchors.centerIn: parent

                AudioControl {
                    text: popup.locale.monthName(popup.view.getMonth())
                    active: popup.picking === "month"
                    tip: "Pick a month"
                    onClicked: popup.picking = popup.picking === "month" ? "" : "month"
                }

                AudioControl {
                    text: Qt.formatDate(popup.view, "yyyy")
                    active: popup.picking === "year"
                    tip: "Pick a year"
                    onClicked: popup.picking = popup.picking === "year" ? "" : "year"
                }
            }
        }

        AudioControl {
            square: true
            visible: popup.picking === ""
            text: "\u{F105}"
            tip: "Next month"
            onClicked: popup.seek(1)
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 7
        rowSpacing: 0
        columnSpacing: 0
        visible: popup.picking === ""

        Repeater {
            model: 7

            PopupText {
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                horizontalAlignment: Text.AlignHCenter
                text: popup.locale.dayName((popup.first + index) % 7, Locale.ShortFormat)
                font.weight: Font.Bold
            }
        }

        // Six weeks always cover a month, so the grid never changes height.
        Repeater {
            model: 42

            CornerRectangle {
                id: cell
                required property int index
                readonly property date day: new Date(popup.view.getFullYear(), popup.view.getMonth(), 1 - popup.viewOffset + index)
                readonly property bool current: day.getMonth() === popup.view.getMonth()
                readonly property bool isToday: popup.isToday(day)

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: label.implicitHeight + Tokens.spacing.small
                radius: Tokens.radius.small
                color: isToday ? Tokens.c.accent : "transparent"

                PopupText {
                    id: label
                    anchors.centerIn: parent
                    text: cell.day.getDate()
                    color: cell.isToday ? Tokens.c.background : cell.current ? Tokens.c.foreground : Tokens.c.muted
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: 0
        columnSpacing: 0
        visible: popup.picking === "month"

        Repeater {
            model: 12

            AudioControl {
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                center: true
                text: popup.locale.monthName(index)
                active: index === popup.view.getMonth()
                onClicked: popup.pickMonth(index)
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: 0
        columnSpacing: 0
        visible: popup.picking === "year"

        Repeater {
            model: 15

            AudioControl {
                required property int index
                readonly property int year: popup.yearStart + index

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                center: true
                text: Qt.formatDate(new Date(year, 0, 1), "yyyy")
                active: year === popup.view.getFullYear()
                onClicked: popup.pickYear(year)
            }
        }
    }

    PopupText {
        Layout.alignment: Qt.AlignHCenter
        text: Qt.formatDateTime(popup.now, "dddd, MMMM d · HH:mm:ss")
        font.pixelSize: Tokens.fontSize + 3
    }
}
