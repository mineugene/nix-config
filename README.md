# nix-config

Reusable Home Manager modules, NixOS modules, overlays, packages, and checks for a Linux workstation and development environment.

This is the public half of a Nix flake. Host definitions, infrastructure, secrets, and personal composition live in a separate private repository. This repository is safe to publish and intended to be consumed as a flake input.

> Notice: this repository is a mirror of a private Git repository.

## Features

- Home Manager modules for shell tools, editors, development toolchains, Git, GPG, SSH, and a Hyprland desktop.
- NixOS modules for base settings, Docker, ZFS, FIDO2/YubiKey, iwd networking, Hyprland with or without NVIDIA, OpenXLR, OpenRGB, and getty autologin.
- An overlay with prebuilt Iosevka SS04 fonts, .NET global tools, pinned packages, Graphify, and a patched `pi-coding-agent`.
- Shared lint building blocks, a development shell, and flake checks for the exported modules and desktop configuration.

## Requirements

- Nix with flakes enabled.
- Linux on `x86_64`.
- Home Manager for the `homeModules` exports.

Some modules install unfree packages. The `rtk` module needs `pkgs.rtk`, which nixpkgs marks unfree. Merge the exported predicate into your nixpkgs configuration when you build `pkgs` yourself:

```nix
nixpkgs.config.allowUnfreePredicate = pkg:
    nix-config.lib.allowUnfreePredicate pkg || myOtherPredicate pkg;
```

## Installation

Add the flake as an input:

```nix
{
    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
        home-manager.url = "github:nix-community/home-manager";
        nix-config.url = "github:mineugene/nix-config";
    };

    outputs = { nixpkgs, home-manager, nix-config, ... }: {
        # Your outputs go here.
    };
}
```

Import the shared Home Manager profile, or select individual modules:

```nix
home-manager.lib.homeManagerConfiguration {
    pkgs = nixpkgs.legacyPackages.x86_64-linux;
    modules = [
        nix-config.homeModules.shared
        {
            home.username = "you";
            home.homeDirectory = "/home/you";
            home.stateVersion = "25.11";
        }
    ];
}
```

`homeModules.shared` is an opinionated tool profile, not a host or user definition. It is also exported as `homeModules.default` and defaults `home.stateVersion` to `25.11`. Set your own state version explicitly.

Use individual modules when the shared profile is too broad:

```nix
modules = [
    nix-config.homeModules.git
    nix-config.homeModules.neovim
    nix-config.homeModules.zsh
];
```

Import NixOS modules into `nixpkgs.lib.nixosSystem`:

```nix
nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
        nix-config.nixosModules.base
        nix-config.nixosModules.nix-gc
    ];
}
```

Apply the overlay when you need its packages:

```nix
nixpkgs.overlays = [ nix-config.overlays.default ];
```

## Modules

### Home Manager

| Module                         | Purpose                                                                        |
| ------------------------------ | ------------------------------------------------------------------------------ |
| `azure-artifacts-credprovider` | Azure Artifacts credential provider for `dotnet` and NuGet                     |
| `bat`                          | `bat` with the TokyoNight theme and `cat` aliases                              |
| `bottom`                       | `btm` system monitor configuration and `top` alias                             |
| `copilot`                      | Node runtime for GitHub Copilot                                                |
| `docker`                       | Docker Compose and an XDG Docker configuration directory                       |
| `dotnet`                       | .NET SDKs, netcoredbg, EasyDotnet, outdated, serve, and ilspycmd               |
| `fd`                           | `fd` ignores and the configured `fd` alias                                     |
| `fzf`                          | FZF history and directory widgets with previews                                |
| `git`                          | Git configuration, aliases, and helper scripts                                 |
| `git-ignore`                   | `git-ignore` plugin and a writable template cache                              |
| `glow`                         | Glow Markdown viewer with image, width, and privacy defaults                   |
| `go`                           | Go, Delve, gopls, and gofumpt                                                  |
| `gpg`                          | GnuPG and gpg-agent with SSH support                                           |
| `graphify`                     | Isolated Graphify CLI and optional Pi guard link                               |
| `hyprland`                     | Hyprland session, theme, Quickshell shell, Rofi, lock, idle, and notifications |
| `jj`                           | Jujutsu                                                                        |
| `less`                         | `less` configuration and alias                                                 |
| `lsd`                          | `lsd` configuration and tree helper                                            |
| `neovim`                       | Neovim with LSP, DAP, formatters, and tree-sitter                              |
| `nixfmt`                       | `nixfmt` formatting configuration                                              |
| `nodejs`                       | Node.js, TypeScript language server, and JavaScript debugger                   |
| `pi`                           | `pi-coding-agent` configuration and declared Pi settings                       |
| `pi-sandbox`                   | Bubblewrap Pi launcher with declared mounts and isolated networking            |
| `python`                       | Python 3.11/3.14, debugpy, and uv                                              |
| `rsync`                        | `rsync` and its default flags                                                  |
| `rtk`                          | `rtk` with telemetry disabled and Codex hooks                                  |
| `rust`                         | Stable Rust toolchain, rust-analyzer, and lldb                                 |
| `ssh`                          | OpenSSH defaults with agent key loading                                        |
| `starship`                     | Starship prompt, including the WSL configuration path                          |
| `tmux`                         | tmux configuration and helper scripts                                          |
| `vim`                          | Vim configuration, plugins, and TokyoNight colors                              |
| `yazi`                         | Yazi file manager with plugins, theme, and `y` wrapper                         |
| `yubikey-touch-notify`         | Notifications for a pending YubiKey touch                                      |
| `zoxide`                       | `zoxide` integration and `cd` aliases                                          |
| `zsh`                          | Zsh configuration, plugins, and widgets                                        |
| `shared`                       | Opinionated profile importing the shell, editor, and CLI modules               |
| `default`                      | Alias for `shared`                                                             |

### NixOS

| Module            | Purpose                                                                         |
| ----------------- | ------------------------------------------------------------------------------- |
| `base`            | Flakes, store optimisation, and the nix-community cache                         |
| `docker`          | Docker 29, veth exclusions, and the active user's Docker group                  |
| `fido2`           | libfido2 udev rules for FIDO2 devices                                           |
| `getty-autologin` | Autologin on one virtual terminal                                               |
| `hyprland`        | Hyprland with UWSM, portals, fastfetch, the session-lock PAM service, and rtkit |
| `hyprland-nvidia` | The Hyprland module plus the NVIDIA driver and power management                 |
| `iwd-networkd`    | iwd, systemd-networkd, systemd-resolved, and the pkexec wrapper                 |
| `nix-gc`          | Daily garbage collection older than 30 days                                     |
| `openxlr`         | PipeWire, OpenXLR, and stable capture routing                                   |
| `openrgb`         | Headless OpenRGB with boot-time RGB blanking                                    |
| `yubikey`         | pcscd, YubiKey udev rules, smartcard support, and touch detection               |
| `zfs`             | ZFS, snapshots, scrub, trim, ZRAM, and VM sysctls                               |

## Custom options

The desktop options belong to `homeModules.hyprland`. The autologin and session-lock options belong to their NixOS modules.

The Pi sandbox launcher options belong to `programs.pi-sandbox` after importing `homeModules.pi-sandbox`.

| Option                                          | Purpose                                                                                                                   |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `mine.desktop.display.monitors`                 | Hardware-verified monitor rules: `output`, `width`, `height`, `refreshHz`, `scale`, `cm`, and SDR-in-HDR luminance values |
| `mine.desktop.theme.defaultMode`                | Initial `dark` or `light` mode when no runtime state exists                                                               |
| `mine.desktop.theme.colors`                     | Semantic palette used by the desktop components                                                                           |
| `mine.desktop.theme.fonts`                      | Interface, serif, and monospace families, packages, and interface size                                                    |
| `mine.desktop.theme.cornerRoundingPower`        | Shared Hyprland and Quickshell corner shape                                                                               |
| `mine.desktop.theme.bar.height`                 | Even bar height in pixels; defaults to twice the interface font size plus four                                            |
| `mine.desktop.theme.bar.trueBlack`              | True-black dark bar canvas for OLED displays                                                                              |
| `mine.desktop.hardware.extraPackages`           | Sensor tools added to the hardware helper's `PATH`                                                                        |
| `mine.desktop.hardware.coolingCommand`          | Host command that reports fan and pump speeds                                                                             |
| `mine.desktop.hardware.cpuPowerCommand`         | Host command that reports CPU package power                                                                               |
| `mine.desktop.audio.extension`                  | QML source directory and packages for an audio popup extension                                                            |
| `mine.desktop.hyprland.launchFromTty`           | Start Hyprland from the login shell after console autologin                                                               |
| `mine.desktop.hyprland.launchTty`               | Virtual terminal used by `launchFromTty`                                                                                  |
| `mine.desktop.hyprland.reloadOnActivation`      | Reload Hyprland after activation when generated files change                                                              |
| `mine.desktop.shell.configPath`                 | Read-only Quickshell configuration path for IPC addressing                                                                |
| `mine.autologin.user`                           | User logged in automatically on the console                                                                               |
| `mine.autologin.tty`                            | Virtual terminal that autologins                                                                                          |
| `mine.sessionLock.yubikey.enable`               | Enable YubiKey FIDO2 unlock for the session lock                                                                          |
| `mine.sessionLock.yubikey.authFile`             | pam_u2f mapping file readable by the logged-in user                                                                       |
| `mine.sessionLock.yubikey.origin`               | pam_u2f relying party shared with enrollment                                                                              |
| `programs.pi-sandbox.enable`                    | Install the Pi sandbox launcher                                                                                           |
| `programs.pi-sandbox.command`                   | Command argv run inside the sandbox                                                                                       |
| `programs.pi-sandbox.packages`                  | Packages whose binaries are added to the sandbox PATH                                                                     |
| `programs.pi-sandbox.readOnlyPaths`             | Host paths mounted read-only at the same path                                                                             |
| `programs.pi-sandbox.readWritePaths`            | Host paths mounted read-write at the same path                                                                            |
| `programs.pi-sandbox.blockedPaths`              | Hidden and refused host paths, added to the built-in list                                                                 |
| `programs.pi-sandbox.throwawayFiles`            | Host files copied in as writable copies that are discarded on exit                                                        |
| `programs.pi-sandbox.environment.passThrough`   | Host environment variable names copied into the sandbox                                                                   |
| `programs.pi-sandbox.environment.set`           | Environment variables set inside the sandbox                                                                              |
| `programs.pi-sandbox.egress.proxySocket`        | Host Unix socket for the egress proxy; unset keeps the sandbox offline                                                    |
| `programs.pi-sandbox.egress.proxyPort`          | Sandbox loopback port forwarded to the egress proxy socket                                                                |
| `programs.graphify.enable`                      | Install Graphify in an isolated Python environment                                                                        |
| `programs.graphify.package`                     | Graphify package and optional dependencies                                                                                |
| `programs.graphify.piGuard.enable`              | Link the Pi guard extension for one-time registration                                                                     |
| `programs.pi-coding-agent.pidevSettings`        | Declared values written into `pidev.json`                                                                                 |
| `programs.azure-artifacts-credprovider.enable`  | Install the Azure Artifacts credential provider                                                                           |
| `programs.azure-artifacts-credprovider.package` | Credential provider package                                                                                               |

### Using the Pi sandbox from a private flake

Import `homeModules.pi-sandbox` in the Home Manager profile, then declare personal paths and environment policy in your private flake. Example:

```nix
{ inputs, ... }:
{
    imports = [ inputs.public.homeModules.pi-sandbox ];

    programs.pi-sandbox = {
        enable = true;
        blockedPaths = [
            "/run/secrets"
            "/mnt/wslg"
            "/home/alice/.config/private-service"
        ];
        readOnlyPaths = [
            "/home/alice/.pi/agent/settings.json"
            "/home/alice/.pi/agent/models.json"
        ];
        readWritePaths = [ "/home/alice/.pi/agent/sessions" ];
        throwawayFiles = [ "/home/alice/.pi/agent/auth.json" ];
        environment.passThrough = [ "OPENAI_API_KEY" ];
        egress.proxySocket = "/run/pi-egress/proxy.sock";
    };
}
```

`blockedPaths` extends built-in protections; it does not replace them. Configure the proxy service, its destination allowlist, and access to its socket in your own flake. Keep secrets out of `readOnlyPaths` and `readWritePaths`; use `throwawayFiles` when Pi needs a writable file copy. The module installs `pi-sandbox`; shell aliases or functions remain private-flake policy.

### Pi sandbox Git protection

Git configuration and hooks are read-only in every writable repository, including submodules, linked worktrees, nested repositories, and bare repositories. The folders above them cannot be renamed or removed. A folder that is not a repository but contains one cannot be the working directory or a `-w` path.

To mount these read-only, the launcher creates missing `hooks` directories, included configuration files, and `commondir` files (containing `.`) on the host. Commands that write Git configuration, such as `git remote add`, fail inside the sandbox.

The sandbox does not protect the following. Do not run Git on them from the host without reviewing them first.

- Repositories, submodules, and linked worktrees created during a session.
- A rebase that the sandbox left unfinished.

Other repository files stay writable, so running them on the host runs whatever the sandbox wrote.

## Packages and overlay

`packages.x86_64-linux` exports `gitleaks`, `iosevka-ss04`, and `yubikey-touch-detector`. `overlays.default` additionally provides the Azure CLI, `bottom`, the .NET global tools, the Iosevka fonts, Graphify, and the patched `pi-coding-agent`.

Packages that carry patches pin the upstream revision in `overlays/pins.json`. The overlays and the Hyprland notification module read that file, so the revision, version, and hashes live in one place.

```sh
just outdated                          # list pins behind upstream
just update-package bottom             # bump to the latest upstream tag
just update-package bottom 0.15.0      # bump to a chosen version
```

`update-package` rewrites the pin stanza and recomputes its hashes. Rebasing a patch is manual; if it no longer applies, the command restores the file and reports the failure. `just check` and `just check-fast` prove the pin still builds, not that it is current.

## Development

```sh
git clone git@github.com:mineugene/nix-config.git
cd nix-config
nix develop
```

| Command                  | Purpose                                                       |
| ------------------------ | ------------------------------------------------------------- |
| `just check`             | Run every flake check                                         |
| `just check-fast`        | Run every check except full font builds                       |
| `just lint`              | Run pre-commit checks and POSIX shell validation              |
| `just fmt`               | Format tracked files                                          |
| `just boundary`          | Check the public/private boundary and scan for leaked secrets |
| `just update [input...]` | Update all inputs or the named inputs                         |

Tests live under `tests/unit/` and `tests/integration/`, with Nix check definitions beside their sources and shared helpers in `tests/utility/`. See [the test layout](tests/README.md).

## Repository layout

| Path                    | Purpose                                     |
| ----------------------- | ------------------------------------------- |
| `flake.nix`             | Flake inputs and entry point                |
| `outputs/default.nix`   | Public export index and composition root    |
| `outputs/checks.nix`    | Check configurations and registry           |
| `home/modules/<name>/`  | Exported Home Manager modules               |
| `home/users/shared/`    | Shared Home Manager profile                 |
| `nixos/modules/<name>/` | Exported NixOS modules                      |
| `overlays/`             | Package overlay, pins, and patched packages |
| `lib/`                  | Shared lint building blocks                 |
| `tests/`                | Unit and integration checks                 |

## Private configuration

The private flake imports this repository through its `public` input and adds host definitions, infrastructure, secrets, and machine-specific settings. The `boundary` check enforces that separation.

## Continuous integration

Forgejo Actions runs fast checks on pull requests and full checks on `main`, release tags, and manual dispatches. Release tags use `vMAJOR.MINOR.PATCH` and must point to commits on `main`.

Configure the repository secret `RELEASE_TOKEN` for creating Forgejo releases.

PR runs use a shallow checkout and do not receive secrets; their fast gate includes the working-tree boundary scan. Trusted runs use full history for secret scanning. Build reuse relies on the persistent runner Nix store.
