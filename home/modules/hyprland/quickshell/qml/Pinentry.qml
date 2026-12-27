pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Connects gpg-agent's pinentry frontend to the desktop dialog over a
// per-user Unix socket. Each request is one connection carrying one JSON line.
Singleton {
    id: root

    readonly property string socketPath: {
        const override = Quickshell.env("SHELL_PINENTRY_SOCKET");
        if (override)
            return override;
        return (Quickshell.env("XDG_RUNTIME_DIR") ?? "") + "/shell-pinentry.sock";
    }

    property bool active: false
    property int requestId: 0
    property var pending: null
    property string mode: "pin"
    property string title: ""
    property string description: ""
    property string prompt: ""
    property string error: ""
    property string okLabel: "OK"
    property string cancelLabel: "Cancel"
    property string notokLabel: ""
    property bool oneButton: false
    property bool repeat: false
    property string repeatPrompt: ""
    property string repeatError: ""

    function stringField(request, key, fallback) {
        return typeof request[key] === "string" ? request[key] : fallback;
    }

    function send(connection, response) {
        if (!connection || !connection.connected)
            return;
        connection.write(JSON.stringify(response) + "\n");
        connection.flush();
    }

    function receive(line, connection) {
        let request = null;
        try {
            request = JSON.parse(line);
        } catch (parseError) {
            request = null;
        }
        if (!request || typeof request !== "object") {
            send(connection, { ok: false, error: "invalid" });
            return;
        }
        if (root.active) {
            send(connection, { ok: false, error: "busy" });
            return;
        }

        root.mode = request.mode === "pin" || request.mode === "message" ? request.mode : "confirm";
        root.title = root.stringField(request, "title", "");
        root.description = root.stringField(request, "description", "");
        root.prompt = root.stringField(request, "prompt", "");
        root.error = root.stringField(request, "error", "");
        root.okLabel = root.stringField(request, "okLabel", "");
        root.cancelLabel = root.stringField(request, "cancelLabel", "");
        root.notokLabel = root.stringField(request, "notokLabel", "");
        root.oneButton = request.oneButton === true;
        root.repeat = request.repeat === true;
        root.repeatPrompt = root.stringField(request, "repeatPrompt", "");
        root.repeatError = root.stringField(request, "repeatError", "");
        root.pending = connection;
        root.requestId++;
        root.active = true;
    }

    function respond(ok, pin) {
        if (!root.active || !root.pending)
            return;
        const response = { ok: ok === true };
        if (response.ok && root.mode === "pin")
            response.pin = typeof pin === "string" ? pin : "";
        root.send(root.pending, response);
        root.pending = null;
        root.active = false;
    }

    function cancel() {
        root.respond(false, "");
    }

    function disconnected(connection) {
        if (root.pending === connection) {
            root.pending = null;
            root.active = false;
        }
    }

    SocketServer {
        active: true
        path: root.socketPath
        handler: Component {
            Socket {
                id: connection
                parser: SplitParser {
                    onRead: line => root.receive(line, connection)
                }
                onConnectedChanged: {
                    if (!connection.connected)
                        root.disconnected(connection);
                }
            }
        }
    }
}
