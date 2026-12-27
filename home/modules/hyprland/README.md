# Hyprland desktop module

`homeModules.hyprland` configures the user side of a Hyprland session: compositor, theme, Quickshell bar and lock, Rofi, notifications, and idle policy. NixOS starts Hyprland through UWSM with `nixosModules.hyprland`, or `hyprland-nvidia` for the NVIDIA driver, modesetting, and suspend/resume handling.

The module does not provide a network stack. The bar's Wi-Fi controls expect iwd's D-Bus API, supplied by `nixosModules.iwd-networkd` or an equivalent composition.

## Usage

```nix
{
    imports = [ nix-config.homeModules.hyprland ];
}
```

## Options

| Option                                     | Default              | Purpose                                                    |
| ------------------------------------------ | -------------------- | ---------------------------------------------------------- |
| `mine.desktop.display.monitors`            | `[]`                 | Verified output rules with mode, scale, and colour setting |
| `mine.desktop.theme.defaultMode`           | `dark`               | Theme used when no runtime state exists                    |
| `mine.desktop.theme.colors`                | built-in palettes    | Semantic colours shared by desktop components              |
| `mine.desktop.theme.fonts`                 | IBM Plex and Iosevka | Interface, serif, and monospace families and packages      |
| `mine.desktop.theme.cornerRoundingPower`   | `4.0`                | Shared Hyprland and Quickshell corner shape                |
| `mine.desktop.theme.bar.height`            | font size × 2 + 4    | Even bar height in pixels                                  |
| `mine.desktop.theme.bar.trueBlack`         | `false`              | True-black dark bar canvas for OLED displays               |
| `mine.desktop.hardware.extraPackages`      | `[]`                 | Sensor tools added to the hardware helper's `PATH`         |
| `mine.desktop.hardware.coolingCommand`     | `null`               | Host command reporting fan and pump speeds                 |
| `mine.desktop.hardware.cpuPowerCommand`    | `null`               | Host command reporting CPU package power                   |
| `mine.desktop.audio.extension`             | `null`               | QML sources and helper packages for an audio popup         |
| `mine.desktop.hyprland.launchFromTty`      | `false`              | Start Hyprland from the login shell on `launchTty`         |
| `mine.desktop.hyprland.launchTty`          | `tty1`               | Terminal used by `launchFromTty`                           |
| `mine.desktop.hyprland.reloadOnActivation` | `false`              | Reload the running compositor after a rebuild              |
| `mine.desktop.shell.configPath`            | read-only            | Quickshell configuration directory used for IPC addressing |

## Commands

```sh
desktop-theme get | set dark | set light | toggle | apply | watch
monitor-topology save | apply | primary
```

| Command                            | Purpose                       |
| ---------------------------------- | ----------------------------- |
| `ui-launcher`                      | Application launcher          |
| `ui-clipboard`                     | Clipboard history             |
| `ui-confirm MESSAGE [AFFIRMATIVE]` | Confirmation dialog           |
| `ui-kill`                          | Choose and terminate a window |
| `ui-power`                         | Session and power actions     |

Theme and radio power state live under `$XDG_STATE_HOME/mineugene-desktop/`; monitor profiles under `$XDG_STATE_HOME/monitor-topologies/`.

## Services

`homeModules.hyprland` also installs `pinentry-quickshell`, a pinentry frontend that sends prompts to the running shell over `$XDG_RUNTIME_DIR/shell-pinentry.sock`. Hosts that select it for `services.gpg-agent.pinentry.package` get the themed dialog; if the shell is not running, gpg-agent receives a cancellation.

| User service                    | Owner                                |
| ------------------------------- | ------------------------------------ |
| `quickshell.service`            | Bar, popups, and notification daemon |
| `hypridle.service`              | Idle listener                        |
| `shell-lock.service`            | Session lock                         |
| `monitor-topology.service`      | Remembered monitor arrangement       |
| `shell-wifi-power.service`      | Remembered Wi-Fi radio state         |
| `shell-bluetooth-power.service` | Remembered Bluetooth radio state     |

Home Manager keeps `wayland.windowManager.hyprland.systemd.enable = false`; the NixOS module keeps `programs.hyprland.withUWSM = true`.

## Session lock

`shell-lock.service` holds `ext-session-lock` and authenticates against the `shell-lock` PAM service. With `mine.sessionLock.yubikey.enable` it asks for the YubiKey PIN and a touch, falling back to the password. Enroll a key into the file named by `mine.sessionLock.yubikey.authFile`:

```sh
nix shell nixpkgs#pam_u2f -c pamu2fcfg -u <user> -o pam://session-lock
```

## Displays

Set `mine.desktop.display.monitors` only with verified output names, modes, refresh rates, and scales. `cm = "auto"` keeps SDR content correct and lets fullscreen HDR surfaces switch; a permanent `hdr` tone-maps the desktop, so validate screenshots and screen sharing first. Emptying the list recovers from a bad display policy through a text console or a previous generation.

## Validation

```sh
just lint
just boundary
just check
nix build .#checks.x86_64-linux.shell-scripts
nix build .#checks.x86_64-linux.pinentry
nix build .#checks.x86_64-linux.quickshell
```

Checks cover helper commands, the pinentry protocol and shell socket, QML and tokens, PipeWire defaults, the Hyprland configuration, and the autologin unit. They do not exercise the lock or real display hardware.
