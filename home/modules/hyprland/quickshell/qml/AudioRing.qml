import QtQuick

BarControl {
    id: root

    property int volume: 0
    property string icon: ""
    property string popup: ""
    property string menuName: ""
    property string tooltip: ""
    signal toggleMute
    signal change(int delta)

    implicitWidth: Tokens.barHeight
    implicitHeight: Tokens.barHeight
    base: Bar.foreground
    tip: Desktop.popup === popup || Desktop.popup === menuName ? "" : tooltip

    onLeftClicked: Desktop.toggle(popup)
    onRightClicked: Desktop.toggle(menuName)
    onMiddleClicked: toggleMute()
    onScrolled: direction => change(direction * 5)

    // The glyph stands outside the ring so a quiet bar can drop the ring alone.
    Ring {
        anchors.fill: parent
        visible: Bar.shown
        value: root.volume
        arc: root.tint
        fill: "transparent"
    }

    BarIcon {
        anchors.fill: parent
        icon: root.icon
        color: root.tint
        adjust: -2
    }
}
