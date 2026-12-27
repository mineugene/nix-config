import QtQuick
import Quickshell

ShellRoot {
    id: test

    property bool finished: false

    function fail(message) {
        if (finished)
            return;
        finished = true;
        console.error("pinentry socket FAILED: " + message);
        Qt.exit(1);
    }

    Connections {
        target: Pinentry
        function onActiveChanged() {
            if (!Pinentry.active)
                return;
            if (Pinentry.mode !== "pin")
                return test.fail("mode was " + Pinentry.mode);
            if (Pinentry.title !== "Test")
                return test.fail("title was " + Pinentry.title);
            if (Pinentry.description !== "Test key")
                return test.fail("description was " + Pinentry.description);
            if (Pinentry.prompt !== "PIN:")
                return test.fail("prompt was " + Pinentry.prompt);
            if (Pinentry.error !== "first error")
                return test.fail("error was " + Pinentry.error);
            if (!Pinentry.repeat || Pinentry.repeatPrompt !== "Repeat it")
                return test.fail("repeat was " + Pinentry.repeatPrompt);
            if (Pinentry.okLabel !== "Continue")
                return test.fail("ok label was " + Pinentry.okLabel);
            if (Pinentry.cancelLabel !== "Abort")
                return test.fail("cancel label was " + Pinentry.cancelLabel);
            Pinentry.respond(true, "s3cret");
            done.restart();
        }
    }

    Timer {
        id: done
        interval: 150
        onTriggered: {
            if (test.finished)
                return;
            test.finished = true;
            console.log("pinentry socket ok");
            Qt.quit();
        }
    }

    Timer {
        interval: 10000
        running: !test.finished
        onTriggered: test.fail("timed out waiting for a pinentry request")
    }
}
