#!/usr/bin/env python3
import json
import os
import socket
import subprocess
import sys
import tempfile
import threading


class FakeShell:
    def __init__(self, path, responses):
        self.path = path
        self.responses = list(responses)
        self.requests = []
        self.server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.server.bind(path)
        self.server.listen(8)
        self.thread = threading.Thread(target=self.serve, daemon=True)
        self.thread.start()

    def serve(self):
        while True:
            try:
                connection, _ = self.server.accept()
            except OSError:
                return
            with connection:
                data = b""
                while not data.endswith(b"\n"):
                    chunk = connection.recv(65536)
                    if not chunk:
                        break
                    data += chunk
                line = data.split(b"\n", 1)[0]
                self.requests.append(json.loads(line.decode("utf-8")))
                response = self.responses.pop(0) if self.responses else {"ok": False}
                connection.sendall((json.dumps(response) + "\n").encode("utf-8"))

    def close(self):
        self.server.close()
        self.thread.join(timeout=2)


def run_pinentry(executable, socket_path, input_text):
    env = os.environ.copy()
    env["SHELL_PINENTRY_SOCKET"] = socket_path
    result = subprocess.run(
        [executable],
        input=input_text.encode("utf-8"),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        env=env,
        timeout=10,
        check=True,
    )
    lines = result.stdout.decode("utf-8").splitlines()
    assert lines and lines[0].startswith("OK Pleased to meet you, process "), lines
    return lines[1:]


def main():
    executable = sys.argv[1]
    with tempfile.TemporaryDirectory() as work:
        socket_path = os.path.join(work, "pinentry.sock")

        shell = FakeShell(socket_path, [{"ok": True, "pin": "pa ss%\nword"}])
        try:
            output = run_pinentry(
                executable,
                socket_path,
                "SETTITLE Vault%20%C3%A9\n"
                "SETDESC Sign%20the_release\n"
                "SETPROMPT _PIN:%0A\n"
                "SETOK A__B\n"
                "SETCANCEL _No\n"
                "SETREPEAT Repeat it\n"
                "SETREPEATERROR Mismatch%20here\n"
                "SETERROR Try%20again\n"
                "GETPIN\n"
                "BYE\n",
            )
            assert output == [
                "OK",
                "OK",
                "OK",
                "OK",
                "OK",
                "OK",
                "OK",
                "OK",
                "S PIN_REPEATED",
                "D pa ss%25%0Aword",
                "OK",
                "OK",
            ], output
            assert shell.requests == [
                {
                    "mode": "pin",
                    "title": "Vault \u00e9",
                    "description": "Sign the_release",
                    "prompt": "PIN:\n",
                    "error": "Try again",
                    "okLabel": "A_B",
                    "cancelLabel": "No",
                    "notokLabel": "",
                    "oneButton": False,
                    "repeat": True,
                    "repeatPrompt": "Repeat it",
                    "repeatError": "Mismatch here",
                }
            ], shell.requests
        finally:
            shell.close()

        os.unlink(socket_path)
        shell = FakeShell(socket_path, [{"ok": False}])
        try:
            output = run_pinentry(executable, socket_path, "GETPIN\nBYE\n")
            assert output == ["ERR 83886179 Operation cancelled", "OK"], output
        finally:
            shell.close()

        os.unlink(socket_path)
        shell = FakeShell(socket_path, [{"ok": False}])
        try:
            output = run_pinentry(
                executable,
                socket_path,
                "SETDESC %1ENumber%1F%3A%20123%0ACounter%1F%3A%2042%0AHolder%1F%3A%20Ada\n"
                "GETPIN\n"
                "BYE\n",
            )
            assert output == [
                "OK",
                "ERR 83886179 Operation cancelled",
                "OK",
            ], output
            assert shell.requests[0]["description"] == "Number: 123\nHolder: Ada", (
                shell.requests
            )
        finally:
            shell.close()

        os.unlink(socket_path)
        shell = FakeShell(socket_path, [{"ok": True}, {"ok": False}, {"ok": True}])
        try:
            output = run_pinentry(
                executable,
                socket_path,
                "SETDESC Confirm this\n"
                "CONFIRM\n"
                "SETDESC One button\n"
                "CONFIRM --one-button\n"
                "SETDESC Notice\n"
                "MESSAGE\n"
                "BYE\n",
            )
            assert output == [
                "OK",
                "OK",
                "OK",
                "ERR 83886194 Not confirmed",
                "OK",
                "OK",
                "OK",
            ], output
            assert [(item["mode"], item["oneButton"]) for item in shell.requests] == [
                ("confirm", False),
                ("confirm", True),
                ("message", True),
            ], shell.requests
        finally:
            shell.close()

        output = run_pinentry(
            executable, os.path.join(work, "missing.sock"), "GETPIN\nBYE\n"
        )
        assert output == ["ERR 83886179 Operation cancelled", "OK"], output

    print("pinentry protocol ok")


if __name__ == "__main__":
    main()
