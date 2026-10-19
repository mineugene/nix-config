import os
import shlex
import shutil
import sys
import tempfile
from pathlib import Path

from tmux_switcher_harness import (
    alternate_screen,
    check,
    client_sessions,
    install_tmux_wrapper,
    run_tmux,
    run_widget,
    start_interactive_shell,
    stop_process,
    wait_for,
)


def run_widget_checks(
    widget, environment, root, directory, stale, row, session_row, failures
):
    calls, choices, _, _ = run_widget(widget, environment, root, row)
    check(
        "directory selection",
        ["new-session", "-d", "-s", directory.name, "-c", str(directory)]
        in [c[0] for c in calls],
        calls,
        failures,
    )
    check("stale directories hidden", str(stale) not in choices, choices, failures)
    check("root directory preserved", "directory\t\t/\t" in choices, choices, failures)

    calls, _, _, _ = run_widget(
        widget,
        environment,
        root,
        row,
        {f"{directory.name}-1": str(directory)},
        key="alt-enter",
    )
    check(
        "alt-enter creates next session",
        ["switch-client", "-t", f"={directory.name}-2"] in [c[0] for c in calls],
        calls,
        failures,
    )

    calls, _, _, _ = run_widget(
        widget, environment, root, session_row, {"work": str(directory)}
    )
    check(
        "inside switches existing session",
        ["switch-client", "-t", "=work"] in [c[0] for c in calls],
        calls,
        failures,
    )

    calls, _, _, output = run_widget(
        widget, environment, root, session_row, {"work": str(directory)}, inside=False
    )
    check(
        "outside attaches with terminal stdin",
        [["attach-session", "-t", "=work"], True] in calls,
        (calls, output),
        failures,
    )

    calls, _, _, _ = run_widget(
        widget, environment, root, row, key="alt-enter", inside=False
    )
    check(
        "outside alt-enter creates and attaches",
        [["attach-session", "-t", f"={directory.name}-1"], True] in calls,
        calls,
        failures,
    )

    calls, _, _, _ = run_widget(
        widget, environment, root, row, {f"{directory.name}-other": str(directory)}
    )
    check(
        "prefix does not match another session",
        any(c[0][0] == "new-session" for c in calls),
        calls,
        failures,
    )

    calls, _, status, output = run_widget(
        widget, environment, root, row, key="alt-enter", fail_create=True
    )
    check(
        "creation failure stops attachment",
        status == 1
        and sum(c[0][0] == "new-session" for c in calls) == 1
        and not any(c[0][0] in ("attach-session", "switch-client") for c in calls)
        and "create failed" in output,
        (calls, output),
        failures,
    )


def pending_restored(pending):
    return pending.exists() and pending.read_text().strip() == "echo unfinished"


def run_zle_assertions(
    binary, environment, root, expected, failures, process, master, screen
):
    ready = root / f"ready-{expected}"
    os.write(master, b'source "$TEST_ZLE_SETUP"\n')
    assert wait_for(ready.exists, process, master, screen), (
        "interactive shell did not initialize"
    )
    screen.clear()
    os.write(master, b"echo unfinished\x1bt")
    attached = wait_for(
        lambda: expected in client_sessions(binary, environment),
        process,
        master,
        screen,
    )
    check(f"ZLE attaches {expected}", attached, f"exit={process.poll()}", failures)
    alternate = wait_for(
        lambda: alternate_screen(screen),
        process,
        master,
        screen,
    )
    check(
        f"tmux renders alternate screen {expected}",
        alternate,
        "no alternate-screen output",
        failures,
    )
    context = root / "attach-context"
    context_text = context.read_text().strip() if context.exists() else "no attachment"
    check(
        f"attachment runs outside ZLE {expected}",
        context.exists() and context_text == "inactive",
        context_text,
        failures,
    )
    marker = root / f"input-{expected}"
    os.write(master, f": > {shlex.quote(str(marker))}\n".encode())
    responsive = wait_for(marker.exists, process, master, screen)
    client_detail = run_tmux(
        binary,
        environment,
        "list-clients",
        "-F",
        "#{client_pid} #{client_flags}",
    ).stdout
    check(
        f"ZLE attachment accepts input {expected}",
        responsive,
        client_detail,
        failures,
    )
    prompt = root / "prompt"
    prompt.unlink(missing_ok=True)
    run_tmux(binary, environment, "detach-client", "-s", f"={expected}")
    assert wait_for(prompt.exists, process, master, screen), (
        "shell prompt did not return"
    )
    pending = root / "pending"
    pending.unlink(missing_ok=True)
    os.write(master, b"\x18r")
    restored = wait_for(
        lambda: pending_restored(pending),
        process,
        master,
        screen,
    )
    pending_text = (
        pending.read_text().strip() if pending.exists() else "no pending input"
    )
    check(f"pending input restored {expected}", restored, pending_text, failures)
    returned = root / f"returned-{expected}"
    os.write(master, b"\x15" + f": > {shlex.quote(str(returned))}\n".encode())
    resumed = wait_for(returned.exists, process, master, screen)
    check(
        f"ZLE prompt resumes {expected}",
        resumed,
        "no shell input after detach",
        failures,
    )


def run_zle_case(binary, environment, root, functions, key, expected, failures):
    environment["TEST_KEY"] = key
    case = (binary, environment, root, expected, failures)
    master, process = start_interactive_shell(root, environment, functions, expected)
    screen = bytearray()
    try:
        run_zle_assertions(*case, process, master, screen)
    finally:
        stop_process(process)
        os.close(master)


def run_zle_cases(widget, environment, binary, root, directory, functions, failures):
    created = run_tmux(
        binary,
        environment,
        "new-session",
        "-d",
        "-s",
        "work",
        "-c",
        str(directory),
    )
    assert created.returncode == 0, created.stderr
    for key, expected in (("", "work"), ("alt-enter", "work-1")):
        run_zle_case(binary, environment, root, functions, key, expected, failures)


def run_zle_checks(widget, environment, binary, root, directory, functions, failures):
    case_args = (widget, environment, binary, root, directory, functions, failures)
    try:
        run_zle_cases(*case_args)
    finally:
        run_tmux(binary, environment, "kill-server")


def run_all(widget, root):
    directory = root / "project with space"
    directory.mkdir()
    stale = root / "deleted"
    binary = root / "bin"
    binary.mkdir()
    stub = binary / "stub"
    stub.write_text(Path(os.environ["switcherStub"]).read_text())
    stub.chmod(0o755)
    for name in ("tmux", "fzf", "zoxide"):
        (binary / name).symlink_to(stub)
    environment = dict(
        os.environ, PATH=f"{binary}:{os.environ['PATH']}", TEST_ROOT=str(root)
    )
    environment.pop("TMUX", None)
    environment.pop("WIDGET", None)
    environment["TEST_DIRS"] = f"{directory}\n{stale}\n/"
    failures = []
    row = f"directory\t\t{directory}\tDIR      {directory}"
    session_row = f"session\twork\t{directory}\tSESSION work"
    run_widget_checks(
        widget, environment, root, directory, stale, row, session_row, failures
    )
    install_tmux_wrapper(binary, environment)
    functions = root / "widgets"
    functions.mkdir()
    (functions / "tmux-session-switcher").symlink_to(widget)
    environment.update(
        HOME=str(root),
        SHELL=shutil.which("zsh"),
        TERM="xterm-256color",
        TEST_SOCKET=str(root / "tmux.sock"),
        TEST_ROW=session_row,
    )
    run_zle_checks(widget, environment, binary, root, directory, functions, failures)
    return failures


def main():
    widget = Path(sys.argv[1]).resolve()
    with tempfile.TemporaryDirectory() as temporary:
        failures = run_all(widget, Path(temporary))
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
