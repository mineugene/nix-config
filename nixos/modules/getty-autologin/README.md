# Getty autologin module

`nixosModules.getty-autologin` logs one user in automatically on one virtual terminal and leaves every other terminal with a login prompt. It replaces only the exec line of `getty@<tty>.service`, so TTY2 remains available as a recovery login.

## Options

| Option                | Default | Purpose                                                       |
| --------------------- | ------- | ------------------------------------------------------------- |
| `mine.autologin.user` | `null`  | User logged in automatically; `null` leaves the normal prompt |
| `mine.autologin.tty`  | `tty1`  | Virtual terminal that autologins                              |

The global `services.getty.autologinUser` is deliberately not used because it also removes the prompt from `autovt@` instances.

## Session launch

Pair this module with `mine.desktop.hyprland.launchFromTty` to start Hyprland from the login shell. Enable both for a boot into a locked session, or neither for a normal console login.

## Rollback

1. Set `mine.autologin.user = null` and `mine.desktop.hyprland.launchFromTty = false`.
2. Rebuild and reboot.
3. Log in at the console and start Hyprland manually:

    ```sh
    uwsm start -e -D Hyprland hyprland.desktop
    ```

The Quickshell lock still starts as a user service, so a manual start shows one extra password prompt.
