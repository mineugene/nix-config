import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam

// The session lock. It starts locked and exits cleanly only after PAM accepts
// the YubiKey PIN or the password; any other exit leaves the compositor
// locked, and the service restarts it.
ShellRoot {
    id: root

    // Empty draws the prompt on every monitor.
    readonly property string primary: Quickshell.env("SHELL_LOCK_MONITOR") ?? ""
    // Hosts with an enrolled YubiKey open on the PIN field.
    readonly property bool yubikey: Quickshell.env("SHELL_LOCK_YUBIKEY") === "1"

    property bool passwordMode: false
    property string password: ""
    property bool checking: false
    property bool failed: false
    property string pending: ""

    readonly property string idleLabel: root.passwordMode || !root.yubikey ? "Password" : "YubiKey PIN"
    readonly property string failureLabel: root.passwordMode || !root.yubikey ? "Authentication failed" : "YubiKey authentication failed"
    // A response prompt repeats the PIN request we just answered, so only a
    // text-info message (the touch cue) replaces the working label.
    readonly property string workingLabel:
        root.context().message !== "" && !root.context().responseRequired ? root.context().message : "Authenticating…"

    function context() {
        return root.passwordMode || !root.yubikey ? pamPassword : pamYubikey;
    }

    function press(event) {
        if (checking) {
            // A touch wait has no timeout, so the prompt must be cancellable.
            if (event.key === Qt.Key_Escape)
                cancel();
            return;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (password !== "")
                submit();
        } else if (event.key === Qt.Key_Backspace) {
            password = password.slice(0, -1);
        } else if (event.key === Qt.Key_Escape || (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) {
            password = "";
        } else if (event.text.length === 1 && event.text >= " " && !(event.modifiers & Qt.ControlModifier)) {
            password += event.text;
            failed = false;
        }
    }

    function submit() {
        pending = password;
        password = "";
        checking = true;
        failed = false;
        context().start();
    }

    function toggleMode() {
        cancel();
        passwordMode = !passwordMode;
    }

    function cancel() {
        pamYubikey.abort();
        pamPassword.abort();
        checking = false;
        pending = "";
        password = "";
        failed = false;
    }

    function answer(context) {
        if (context.responseRequired && root.pending !== "") {
            context.respond(root.pending);
            root.pending = "";
        }
    }

    function complete(result) {
        pending = "";
        checking = false;
        if (result === PamResult.Success) {
            lock.locked = false;
            quit.start();
        } else {
            failed = true;
        }
    }

    function fail() {
        pending = "";
        checking = false;
        failed = true;
    }

    PamContext {
        id: pamYubikey
        config: "shell-lock-fido2"

        onResponseRequiredChanged: root.answer(pamYubikey)
        onCompleted: result => root.complete(result)
        onError: root.fail()
    }

    PamContext {
        id: pamPassword
        config: "shell-lock"

        onResponseRequiredChanged: root.answer(pamPassword)
        onCompleted: result => root.complete(result)
        onError: root.fail()
    }

    // The unlock request must reach the compositor before the process exits.
    Timer {
        id: quit
        interval: 200
        onTriggered: Qt.quit()
    }

    WlSessionLock {
        id: lock
        locked: true

        WlSessionLockSurface {
            id: surface
            color: Tokens.c.background

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => root.press(event)

                CornerRectangle {
                    id: field
                    visible: root.primary === "" || surface.screen.name === root.primary
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 40
                    width: 320
                    height: 52
                    radius: Tokens.radius.general
                    color: Tokens.c.surface
                    border.width: Tokens.borderWidth
                    border.color: root.checking ? Tokens.c.green : root.failed ? Tokens.c.red : Tokens.c.accent

                    Behavior on border.color {
                        ColorAnimation {
                            duration: Tokens.fast
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 2 * Tokens.spacing.normal
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideLeft
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.fontSize + 2
                        color: root.password === "" ? Tokens.c.muted : Tokens.c.foreground
                        text: root.checking ? root.workingLabel : root.password !== "" ? "•".repeat(root.password.length) : root.failed ? root.failureLabel : root.idleLabel
                    }
                }

                // A password prompt stays reachable when the YubiKey is absent
                // or its PIN fails; the choice lasts only for this lock.
                Text {
                    id: toggle
                    visible: root.yubikey
                    anchors.horizontalCenter: field.horizontalCenter
                    anchors.top: field.bottom
                    anchors.topMargin: Tokens.spacing.normal
                    text: root.passwordMode ? "Use YubiKey" : "Use password"
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.fontSize
                    color: toggleArea.containsMouse ? Tokens.c.foreground : Tokens.c.muted

                    MouseArea {
                        id: toggleArea
                        anchors.fill: parent
                        anchors.margins: -Tokens.spacing.small
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleMode()
                    }
                }
            }
        }
    }
}
