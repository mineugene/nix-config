import QtQuick

// A small text or glyph button for popup rows and grids. Icon buttons keep the
// row height of a plain text button while drawing a larger glyph, so swapping
// the glyph never resizes them.
CornerRectangle {
    id: root

    property string text: ""
    property bool active: false
    property bool glyph: false
    property string trailing: ""
    property bool square: false
    // Center the label in the button; the default pads it from the left.
    property bool center: false
    property real adjust: 0
    property string tip: ""
    signal clicked

    readonly property bool icon: square || glyph

    implicitWidth: square ? implicitHeight : label.implicitWidth + 2 * Tokens.spacing.small
    implicitHeight: sizing.implicitHeight + Tokens.spacing.small + 2
    radius: Tokens.radius.small
    color: area.containsMouse && enabled ? Tokens.c.surfaceHover : "transparent"
    opacity: enabled ? 1 : 0.5

    // Invisible, but it fixes the row height to the plain text size so a larger
    // icon glyph cannot thicken its button.
    PopupText {
        id: sizing
        visible: false
        text: "M"
    }

    PopupText {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.icon ? -1 : 0
        x: root.icon || root.center ? 0 : Tokens.spacing.small
        width: root.icon || root.center ? parent.width : parent.width - 2 * Tokens.spacing.small - trailingLabel.width
        text: root.text
        color: root.active ? Tokens.c.accent : Tokens.c.foreground
        // The icon font carries the glyphs; the interface font does not.
        font.family: root.icon ? Tokens.monoFamily : Tokens.fontFamily
        font.pixelSize: root.icon ? Tokens.fontSize + 3 + root.adjust : Tokens.fontSize + 1
        horizontalAlignment: root.icon || root.center ? Text.AlignHCenter : Text.AlignLeft
        elide: root.icon ? Text.ElideNone : Text.ElideRight
    }

    PopupText {
        id: trailingLabel
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: Tokens.spacing.small
        visible: root.trailing !== ""
        width: visible ? implicitWidth : 0
        text: root.trailing
        color: label.color
        font.family: Tokens.monoFamily
        font.pixelSize: Tokens.fontSize + 3
    }

    Tip {
        target: root
        text: root.tip
        hovered: area.containsMouse && root.enabled
    }

    MouseArea {
        id: area
        anchors.fill: parent
        // Item.enabled does not reach a child MouseArea, so the click handler
        // must gate on the control itself.
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}