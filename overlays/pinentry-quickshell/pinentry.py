#!/usr/bin/env python3
import json
import os
import socket
import sys

CANCEL_ERROR = "ERR 83886179 Operation cancelled"
NOT_CONFIRMED = "ERR 83886194 Not confirmed"


def unescape(value):
    data = bytearray()
    i = 0
    while i < len(value):
        if value[i] == "%" and i + 2 < len(value):
            try:
                data.append(int(value[i + 1 : i + 3], 16))
                i += 3
                continue
            except ValueError:
                pass
        data.extend(value[i].encode("utf-8", "replace"))
        i += 1
    return data.decode("utf-8", "replace")


def escape(value):
    return value.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def clean_description(value):
    lines = []
    for line in value.split("\n"):
        clean = line.replace("\x1e", "").replace("\x1f", "")
        if clean.strip().startswith("Counter:"):
            continue
        lines.append(clean)
    return "\n".join(lines)


def strip_accelerators(value):
    result = []
    i = 0
    while i < len(value):
        if value[i] == "_":
            if i + 1 < len(value) and value[i + 1] == "_":
                result.append("_")
                i += 2
                continue
            i += 1
            continue
        result.append(value[i])
        i += 1
    return "".join(result)


def reply(line):
    sys.stdout.write(line + "\n")
    sys.stdout.flush()


def socket_path():
    path = os.environ.get("SHELL_PINENTRY_SOCKET")
    if path:
        return path
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    if not runtime_dir:
        return None
    return os.path.join(runtime_dir, "shell-pinentry.sock")


def ask(request):
    path = socket_path()
    if not path:
        return None

    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        sock.settimeout(1.0)
        sock.connect(path)
        sock.settimeout(None)
        sock.sendall((json.dumps(request, ensure_ascii=False) + "\n").encode("utf-8"))
        with sock.makefile("rb") as stream:
            line = stream.readline()
    except OSError:
        return None
    finally:
        sock.close()

    if not line:
        return None
    try:
        response = json.loads(line.decode("utf-8", "replace"))
    except (UnicodeDecodeError, json.JSONDecodeError):
        return None
    return response if isinstance(response, dict) else None


def main():
    # GnuPG waits for the Assuan greeting before sending any commands.
    reply(f"OK Pleased to meet you, process {os.getpid()}")

    fields = {
        "title": "",
        "description": "",
        "prompt": "",
        "error": "",
        "ok": "",
        "cancel": "",
        "notok": "",
        "repeat": "",
        "repeat_error": "",
    }
    repeat_enabled = False

    def reset():
        nonlocal fields, repeat_enabled
        fields = {key: "" for key in fields}
        repeat_enabled = False

    def request(mode, one_button=False):
        return {
            "mode": mode,
            "title": fields["title"],
            "description": fields["description"],
            "prompt": fields["prompt"],
            "error": fields["error"],
            "okLabel": fields["ok"],
            "cancelLabel": fields["cancel"],
            "notokLabel": fields["notok"],
            "oneButton": one_button,
            "repeat": repeat_enabled,
            "repeatPrompt": fields["repeat"],
            "repeatError": fields["repeat_error"],
        }

    text_fields = {
        "SETTITLE": "title",
        "SETDESC": "description",
        "SETERROR": "error",
        "SETREPEATERROR": "repeat_error",
    }
    label_fields = {
        "SETPROMPT": "prompt",
        "SETOK": "ok",
        "SETCANCEL": "cancel",
        "SETNOTOK": "notok",
    }

    for raw in sys.stdin:
        line = raw.rstrip("\r\n")
        if not line:
            continue
        command, _, argument = line.partition(" ")
        command = command.upper()

        if command in text_fields:
            value = unescape(argument)
            if command == "SETDESC":
                value = clean_description(value)
            fields[text_fields[command]] = value
            reply("OK")
        elif command in label_fields:
            fields[label_fields[command]] = strip_accelerators(unescape(argument))
            reply("OK")
        elif command == "SETREPEAT":
            fields["repeat"] = unescape(argument)
            repeat_enabled = True
            reply("OK")
        elif command in (
            "SETTIMEOUT",
            "SETKEYINFO",
            "SETQUALITYBAR",
            "SETQUALITYBAR_TT",
            "SETGENPIN",
            "SETGENPIN_TT",
            "SETREPEATOK",
            "SETMESSAGE",
            "SETCLEARPASSPHRASE",
        ):
            reply("OK")
        elif command == "OPTION":
            key, _, value = argument.partition("=")
            if key in (
                "default-ok",
                "default-cancel",
                "default-notok",
                "default-prompt",
            ):
                fields[key.removeprefix("default-")] = strip_accelerators(
                    unescape(value)
                )
            reply("OK")
        elif command == "RESET":
            reset()
            reply("OK")
        elif command == "NOP":
            reply("OK")
        elif command == "GETINFO":
            info = unescape(argument)
            if info == "pid":
                reply(f"D {os.getpid()}")
            elif info == "flavor":
                reply("D quickshell")
            elif info == "version":
                reply("D 1.0")
            else:
                reply("D ")
            reply("OK")
        elif command == "GETPIN":
            response = ask(request("pin"))
            fields["error"] = ""
            if response is None:
                reply(CANCEL_ERROR)
            elif response.get("ok") is True and isinstance(response.get("pin"), str):
                if repeat_enabled:
                    # Tells gpg-agent the frontend verified both entries match.
                    reply("S PIN_REPEATED")
                sys.stdout.write("D " + escape(response["pin"]) + "\nOK\n")
                sys.stdout.flush()
            else:
                reply(CANCEL_ERROR)
        elif command in ("CONFIRM", "MESSAGE"):
            one_button = command == "MESSAGE" or "--one-button" in argument.split()
            response = ask(
                request("message" if command == "MESSAGE" else "confirm", one_button)
            )
            fields["error"] = ""
            if response is None:
                reply(CANCEL_ERROR)
            elif response.get("ok") is True:
                reply("OK")
            elif command == "MESSAGE":
                reply(CANCEL_ERROR)
            else:
                reply(NOT_CONFIRMED)
        elif command == "BYE":
            reply("OK")
            break
        else:
            reply("ERR 83886254 Invalid option")


if __name__ == "__main__":
    main()
