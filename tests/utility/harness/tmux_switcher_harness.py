import fcntl
import json
import os
import pty
import re
import select
import shutil
import struct
import subprocess
import termios
import time
from functools import partial
from pathlib import Path


def controlling_terminal(terminal):
    os.setsid()
    fd = os.open(terminal, os.O_RDWR)
    fcntl.ioctl(fd, termios.TIOCSCTTY, 0)
    os.close(fd)


def safe_read(fd):
    try:
        return os.read(fd, 4096)
    except OSError:
        return b""


def read_pty(master):
    try:
        output = b"".join(iter(lambda: safe_read(master), b""))
    finally:
        os.close(master)
    return output.decode()


def run_widget(
    widget,
    environment,
    root,
    row,
    sessions=None,
    key="",
    inside=True,
    fail_create=False,
):
    (root / "sessions").write_text(json.dumps(sessions or {}))
    (root / "calls").write_text("")
    env = dict(environment, TEST_ROW=row, TEST_KEY=key)
    if inside:
        env["TMUX"] = "test"
    if fail_create:
        env["TEST_FAIL_CREATE"] = "1"
    master, slave = pty.openpty()
    result = subprocess.run(
        ["zsh", "-f", str(widget)],
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=slave,
        stderr=slave,
        preexec_fn=partial(controlling_terminal, os.ttyname(slave)),
        timeout=60,
    )
    os.close(slave)
    output = read_pty(master)
    calls = [json.loads(line) for line in (root / "calls").read_text().splitlines()]
    return calls, (root / "choices").read_text(), result.returncode, output


def check(name, condition, detail, failures):
    if condition:
        print(f"PASS {name}")
        return
    failures.append(name)
    print(f"FAIL {name}: {detail}")


def install_tmux_wrapper(binary, environment):
    real_tmux = shutil.which("tmux")
    (binary / "tmux").unlink()
    (binary / "tmux").write_text(Path(os.environ["tmuxWrapper"]).read_text())
    environment["REAL_TMUX"] = real_tmux
    (binary / "tmux").chmod(0o755)


def run_tmux(binary, environment, *args):
    return subprocess.run(
        [str(binary / "tmux"), *args],
        env=environment,
        capture_output=True,
        text=True,
        timeout=30,
    )


def client_sessions(binary, environment):
    result = run_tmux(binary, environment, "list-clients", "-F", "#{session_name}")
    return result.stdout.splitlines()


def alternate_screen(screen):
    return re.search(rb"\x1b\[\?(?:47|1047|1049)h", screen) is not None


def read_available(master, screen):
    if not select.select([master], [], [], 0.05)[0]:
        return True
    try:
        screen.extend(os.read(master, 65536))
    except OSError:
        return False
    return True


def keep_waiting(predicate, process, master, screen):
    if predicate():
        return False
    if process.poll() is not None:
        return False
    return read_available(master, screen)


def wait_for(predicate, process, master, screen):
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline and keep_waiting(
        predicate, process, master, screen
    ):
        pass
    return predicate()


def start_interactive_shell(root, environment, functions, expected):
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))
    environment.update(
        TEST_FUNCTIONS=str(functions),
        TEST_ATTACH_CONTEXT=str(root / "attach-context"),
        TEST_PENDING=str(root / "pending"),
        TEST_PROMPT=str(root / "prompt"),
        TEST_READY=str(root / f"ready-{expected}"),
        TEST_ZLE_SETUP=os.environ["zleSetup"],
    )
    process = subprocess.Popen(
        ["zsh", "-f", "-i"],
        env=environment,
        stdin=slave,
        stdout=slave,
        stderr=slave,
        preexec_fn=partial(controlling_terminal, os.ttyname(slave)),
    )
    os.close(slave)
    return master, process


def stop_process(process):
    if process.poll() is not None:
        return
    process.kill()
    process.wait(timeout=15)
