# Hyprland desktop module

`homeModules.hyprland` configures the user side of a Hyprland session: the compositor, theme, Quickshell bar and lock, Rofi, notifications, and idle policy. NixOS installs and starts Hyprland through UWSM, usually with `nixosModules.hyprland` or `nixosModules.hyprland-nvidia`.

The module configures the desktop; it does not provide a network stack. The bar's Wi-Fi controls expect iwd's D-Bus API, supplied by `nixosModules.iwd-networkd` or an equivalent composition.

## Usage

```nix
{
    imports = [ nix-config.homeModules.hyprland ];
}
```

Import the matching NixOS module on the system side:

```nix
modules = [
    nix-config.nixosModules.hyprland
];
```

Use `hyprland-nvidia` instead when the host needs the NVIDIA driver, modesetting, and suspend/resume handling.

## Options

| Option                                     | Default              | Purpose                                                                                   |
| ------------------------------------------ | -------------------- | ----------------------------------------------------------------------------------------- |
| `mine.desktop.display.monitors`            | `[]`                 | Hardware-verified output rules with mode, scale, colour management, and SDR-in-HDR values |
| `mine.desktop.theme.defaultMode`           | `dark`               | Theme used when no runtime state exists                                                   |
| `mine.desktop.theme.colors`                | built-in palettes    | Semantic colours shared by desktop components                                             |
| `mine.desktop.theme.fonts`                 | IBM Plex and Iosevka | Interface, serif, and monospace families, packages, and interface size                    |
| `mine.desktop.theme.cornerRoundingPower`   | `2.0`                | Shared Hyprland and Quickshell corner shape                                               |
| `mine.desktop.theme.bar.height`            | font size × 2 + 4    | Even bar height in pixels                                                                 |
| `mine.desktop.theme.bar.trueBlack`         | `false`              | True-black dark bar canvas for OLED displays                                              |
| `mine.desktop.hardware.extraPackages`      | `[]`                 | Sensor tools added to the hardware helper's `PATH`                                        |
| `mine.desktop.hardware.coolingCommand`     | `null`               | Host command reporting `cpu_fan_rpm` and `aio_pump_rpm`                                   |
| `mine.desktop.hardware.cpuPowerCommand`    | `null`               | Host command reporting CPU package power                                                  |
| `mine.desktop.audio.extension`             | `null`               | QML source directory and helper packages for an audio popup extension                     |
| `mine.desktop.hyprland.launchFromTty`      | `false`              | Start Hyprland from the login shell after console autologin                               |
| `mine.desktop.hyprland.launchTty`          | `tty1`               | Terminal used by `launchFromTty`                                                          |
| `mine.desktop.hyprland.reloadOnActivation` | `false`              | Reload the running compositor when generated files change                                 |
| `mine.desktop.shell.configPath`            | read-only            | Quickshell configuration directory used for IPC addressing                                |

Positions are not declared in `mine.desktop.display.monitors`; `monitor-topology.service` restores the remembered arrangement.

## Theme and commands

`theme/palette.nix` is the colour source of truth. Hyprland, Quickshell, Rofi, GTK/Qt preferences, Ghostty, and the console consume the semantic palette.

```sh
desktop-theme get
desktop-theme set dark
desktop-theme set light
desktop-theme toggle
desktop-theme apply
desktop-theme watch
```

The selected mode is stored under `$XDG_STATE_HOME/mineugene-desktop/theme`.

Other entry points:

| Command                            | Purpose                                       |
| ---------------------------------- | --------------------------------------------- |
| `monitor-topology apply`           | Restore the saved monitor topology            |
| `monitor-topology save`            | Save the current topology and primary monitor |
| `monitor-topology primary`         | Print the primary output                      |
| `ui-launcher`                      | Application launcher                          |
| `ui-clipboard`                     | Clipboard history                             |
| `ui-confirm MESSAGE [AFFIRMATIVE]` | Confirmation dialog                           |
| `ui-kill`                          | Choose and terminate a window                 |
| `ui-power`                         | Session and power actions                     |

Profiles live in `$XDG_STATE_HOME/monitor-topologies/layouts.json` with modes `0700` and `0600`. Displays are matched by make, model, and serial, not connector name. Applying a profile waits for Hyprland to report the rules active, bounded by `MONITOR_TOPOLOGY_APPLY_DEADLINE_SECONDS` (default 10).

## Service ownership

| User service               | Owner                                            |
| -------------------------- | ------------------------------------------------ |
| `quickshell.service`       | Bar, popups, and notification daemon             |
| `hypridle.service`         | Idle listener                                    |
| `shell-lock.service`       | Session lock                                     |
| `monitor-topology.service` | Topology detection, restoration, and persistence |

`desktop-theme.service` is a one-shot theme application service. Home Manager keeps `wayland.windowManager.hyprland.systemd.enable = false`; the NixOS module keeps `programs.hyprland.withUWSM = true`.

## Session lock

`shell-lock.service` runs `lock.qml`, which holds `ext-session-lock` and authenticates against the `shell-lock` PAM service. A successful unlock exits cleanly and leaves the service stopped. A crash leaves the compositor locked and restarts the service.

When `mine.sessionLock.yubikey.enable` is set, the lock uses `shell-lock-fido2` and asks for the YubiKey PIN followed by a touch. A "Use password" control switches back to the password service until that lock ends.

Enroll each key with the configured origin, join the printed credentials with `:`, and store the line in the file named by `mine.sessionLock.yubikey.authFile`:

```sh
nix shell nixpkgs#pam_u2f -c pamu2fcfg -u <user> -o pam://session-lock
```

The lock reads the mapping as the logged-in user, so the file must be readable by that user. The FIDO2 retry counter is shared with any LUKS `systemd-fido2` token on the same key.

## HDR and 10-bit output

Set `mine.desktop.display.monitors` only with verified output names, modes, refresh rates, and scales. Each rule defaults to `cm = "auto"`: a wide-gamut SDR desktop where fullscreen HDR surfaces may switch to HDR. A permanent `hdr` desktop tone-maps SDR content; validate screenshots and screen sharing before enabling it.

The SDR-in-HDR defaults are dim on bright panels. Tune `sdrSaturation`, `sdrMinLuminance`, and `sdrMaxLuminance` with live `hyprctl eval` before committing. To roll back a bad display policy, empty the monitor list and rebuild from a text console or a previous generation.

## Rebuilds and boot

Reloading Hyprland is explicit unless `mine.desktop.hyprland.reloadOnActivation = true`. A reload re-applies the remembered monitor layout and moves the pointer to the primary monitor.

`mine.desktop.hyprland.launchFromTty` writes a guarded login-shell block that starts Hyprland through UWSM on `launchTty` when no Wayland display is set. Pair it with `nixosModules.getty-autologin` for a boot into a locked session.

## Validation

```sh
just lint
just boundary
just check
nix build .#checks.x86_64-linux.shell-scripts
nix build .#checks.x86_64-linux.quickshell
nix build .#checks.x86_64-linux.hyprland-lua
nix build .#checks.x86_64-linux.getty-autologin
```

The checks cover helper commands, QML and generated tokens, PipeWire default-device selection, the Hyprland configuration, and the autologin unit. They do not exercise the lock or real display hardware. Before rebooting, build the downstream host without activating it and run `hyprctl configerrors` in the live session.
