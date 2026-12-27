import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Modal pinentry dialog. The frame is only as large as its content and sits
// centered over the primary monitor while a pinentry request is active.
PanelWindow {
    id: dialog

    readonly property bool pinMode: Pinentry.mode === "pin"
    readonly property bool showRepeat: dialog.pinMode && Pinentry.repeat
    readonly property string errorText: dialog.localError !== "" ? dialog.localError : Pinentry.error
    readonly property string okText: Pinentry.okLabel !== "" ? Pinentry.okLabel : "OK"
    readonly property string cancelText: Pinentry.cancelLabel !== "" ? Pinentry.cancelLabel : "Cancel"
    readonly property string repeatLabel: Pinentry.repeatPrompt !== "" ? Pinentry.repeatPrompt : "Repeat passphrase"
    readonly property string repeatErrorText: Pinentry.repeatError !== "" ? Pinentry.repeatError : "Passphrases do not match"
    readonly property int fontSize: Tokens.fontSize + 3
    readonly property string headingText: {
        if (Pinentry.title !== "")
            return Pinentry.title;
        if (dialog.pinMode)
            return "Authentication required";
        return Pinentry.mode === "confirm" ? "Confirmation required" : "Message";
    }
    readonly property color markerColor: dialog.errorText !== "" ? Tokens.c.red : dialog.pinMode ? Tokens.c.accent : Pinentry.mode === "confirm" ? Tokens.c.yellow : Tokens.c.muted
    readonly property real padX: Tokens.spacing.large
    readonly property real padY: Tokens.spacing.normal
    readonly property real contentHeight: layout.implicitHeight + 2 * padY

    property string localError: ""

    function reset() {
        pinInput.text = "";
        repeatInput.text = "";
        localError = "";
        Qt.callLater(dialog.focusEntry);
    }

    function focusEntry() {
        if (!dialog.visible)
            return;
        if (dialog.pinMode)
            pinInput.forceActiveFocus();
        else
            keyHandler.forceActiveFocus();
    }

    function submit() {
        if (!dialog.visible)
            return;
        if (dialog.pinMode) {
            if (dialog.showRepeat && pinInput.text !== repeatInput.text) {
                dialog.localError = dialog.repeatErrorText;
                repeatInput.text = "";
                repeatInput.forceActiveFocus();
                return;
            }
            Pinentry.respond(true, pinInput.text);
        } else {
            Pinentry.respond(true, "");
        }
    }

    function cancel() {
        Pinentry.cancel();
    }

    component DialogField: CornerRectangle {
        id: field
        property alias text: input.text
        property alias echoMode: input.echoMode
        property string placeholder: ""
        signal accepted

        implicitHeight: Math.round(dialog.fontSize * 1.4) + 2 * Tokens.spacing.small
        radius: Tokens.radius.general
        color: Tokens.c.surfaceAlt
        border.width: Tokens.borderWidth
        border.color: input.activeFocus ? Tokens.c.accent : Tokens.c.border

        Text {
            anchors {
                left: parent.left
                right: parent.right
                leftMargin: Tokens.spacing.normal
                rightMargin: Tokens.spacing.normal
                verticalCenter: parent.verticalCenter
            }
            visible: input.text.length === 0 && field.placeholder !== ""
            text: field.placeholder
            color: Tokens.c.muted
            font.family: Tokens.fontFamily
            font.pixelSize: dialog.fontSize
            elide: Text.ElideRight
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Tokens.spacing.normal
            anchors.rightMargin: Tokens.spacing.normal
            verticalAlignment: TextInput.AlignVCenter
            color: Tokens.c.foreground
            selectionColor: Tokens.c.accent
            selectedTextColor: Tokens.c.surface
            font.family: Tokens.fontFamily
            font.pixelSize: dialog.fontSize
            echoMode: TextInput.Password
            passwordCharacter: "\u2022"
            clip: true
            onAccepted: field.accepted()
            onTextChanged: {
                if (dialog.localError !== "")
                    dialog.localError = "";
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    dialog.cancel();
                    event.accepted = true;
                } else if (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier)) {
                    input.text = "";
                    event.accepted = true;
                }
            }
        }
    }

    component DialogButton: CornerRectangle {
        id: button
        property string label: ""
        property bool primary: false
        signal clicked

        implicitWidth: Math.max(labelItem.implicitWidth + 2 * Tokens.spacing.normal, 6 * dialog.fontSize)
        implicitHeight: labelItem.implicitHeight + 2 * Tokens.spacing.small
        radius: Tokens.radius.small
        color: button.primary ? (buttonArea.containsMouse ? Qt.lighter(Tokens.c.accent, 1.12) : Tokens.c.accent) : buttonArea.containsMouse ? Tokens.c.surfaceHover : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Tokens.fast
                easing.type: Easing.OutQuad
            }
        }

        PopupText {
            id: labelItem
            anchors.centerIn: parent
            text: button.label
            color: button.primary ? Tokens.c.background : Tokens.c.foreground
            font.pixelSize: dialog.fontSize
            font.weight: button.primary ? Font.Bold : Font.Normal
        }

        MouseArea {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    visible: Pinentry.active
    screen: Desktop.screen
    focusable: visible
    color: "transparent"
    implicitWidth: Math.min(30 * Tokens.fontSize, screen ? screen.width - 2 * Tokens.spacing.normal : 30 * Tokens.fontSize)
    implicitHeight: contentHeight
    mask: Region {
        item: frame
    }
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "shell-pinentry"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: {
        if (visible)
            reset();
    }

    Connections {
        target: Pinentry
        function onRequestIdChanged() {
            dialog.reset();
        }
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: true
        z: -1
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                dialog.cancel();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                dialog.submit();
                event.accepted = true;
            }
        }
    }

    CornerRectangle {
        id: frame
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: dialog.contentHeight
        radius: Tokens.radius.general
        color: Tokens.c.surface
        border.width: Tokens.borderWidth
        border.color: dialog.errorText !== "" ? Tokens.c.red : Tokens.c.border

        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.topMargin: dialog.padY
            anchors.bottomMargin: dialog.padY
            anchors.leftMargin: dialog.padX
            anchors.rightMargin: dialog.padX
            spacing: Tokens.spacing.small

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                PopupText {
                    Layout.alignment: Qt.AlignVCenter
                    text: "\u{F023}"
                    color: dialog.markerColor
                    font.family: Tokens.monoFamily
                    font.pixelSize: Tokens.fontSize + 3
                }

                PopupText {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    text: dialog.headingText
                    wrapMode: Text.Wrap
                    font.pixelSize: dialog.fontSize + 2
                    font.weight: Font.Bold
                }
            }

            PopupText {
                Layout.fillWidth: true
                visible: Pinentry.description !== ""
                text: Pinentry.description
                wrapMode: Text.Wrap
                font.pixelSize: dialog.fontSize
            }

            PopupText {
                Layout.fillWidth: true
                visible: dialog.errorText !== ""
                text: dialog.errorText
                color: Tokens.c.red
                wrapMode: Text.Wrap
                font.pixelSize: dialog.fontSize
                font.weight: Font.Bold
            }

            DialogField {
                id: pinInput
                Layout.fillWidth: true
                visible: dialog.pinMode
                placeholder: Pinentry.prompt
                echoMode: TextInput.Password
                onAccepted: dialog.submit()
            }

            DialogField {
                id: repeatInput
                Layout.fillWidth: true
                visible: dialog.showRepeat
                placeholder: dialog.repeatLabel
                echoMode: TextInput.Password
                onAccepted: dialog.submit()
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spacing.small
                spacing: Tokens.spacing.small

                Item {
                    Layout.fillWidth: true
                }

                DialogButton {
                    visible: !Pinentry.oneButton
                    label: dialog.cancelText
                    onClicked: dialog.cancel()
                }

                DialogButton {
                    visible: !Pinentry.oneButton && Pinentry.notokLabel !== ""
                    label: Pinentry.notokLabel
                    onClicked: dialog.cancel()
                }

                DialogButton {
                    label: dialog.okText
                    primary: true
                    onClicked: dialog.submit()
                }
            }
        }
    }
}
