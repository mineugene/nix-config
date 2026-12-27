{
    config,
    lib,
    pkgs,
    osConfig ? { },
    ...
}:
let
    shellConfig = import ./config.nix {
        inherit
            config
            lib
            pkgs
            osConfig
            ;
    };
    homePackage =
        name: builtins.head (builtins.filter (package: package.name == name) config.home.packages);
    desktopTheme = homePackage "desktop-theme";
    monitorTopology = homePackage "monitor-topology";
    uiConfirm = homePackage "ui-confirm";
    uiPower = homePackage "ui-power";
    uiKill = homePackage "ui-kill";
    pinentryQuickshell = import ../../../../overlays/pinentry-quickshell/package.nix { inherit pkgs; };
    script =
        {
            name,
            file,
            inputs ? [ ],
            env ? { },
            extra ? { },
        }:
        pkgs.writeShellApplication (
            {
                inherit name;
                runtimeInputs = inputs;
                runtimeEnv = env;
                text = builtins.readFile file;
            }
            // extra
        );
    audioCommand = script {
        name = "shell-audio";
        file = ./scripts/audio.sh;
        inputs = [
            pkgs.coreutils
            pkgs.gawk
            pkgs.jq
            pkgs.pipewire
            pkgs.pulseaudio
            pkgs.wireplumber
        ];
    };
    popupHelpers = {
        SCAN_LIFECYCLE_LIB = ./scripts/scan-lifecycle.sh;
        THEMED_ROFI_LIB = ../rofi/lib/themed-rofi.sh;
        RADIO_POWER_LIB = ./scripts/radio-power.sh;
    };
    bluetoothCommand = script {
        name = "shell-bluetooth";
        file = ./scripts/bluetooth.sh;
        env = popupHelpers;
        inputs = [
            desktopTheme
            monitorTopology
            pkgs.bluez
            pkgs.coreutils
            pkgs.gnugrep
            pkgs.gnused
            pkgs.jq
            pkgs.rofi
        ];
    };
    hardwareStatus = script {
        name = "shell-hardware-status";
        file = ./scripts/hardware-status.sh;
        inputs = [
            pkgs.coreutils
            pkgs.gawk
            pkgs.hyprland
            pkgs.jq
        ]
        ++ config.mine.desktop.hardware.extraPackages;
        env = {
            SHELL_HARDWARE_INTERVAL = "1.5";
        }
        // lib.optionalAttrs (config.mine.desktop.hardware.coolingCommand != null) {
            SHELL_HARDWARE_COOLING_CMD = config.mine.desktop.hardware.coolingCommand;
        }
        // lib.optionalAttrs (config.mine.desktop.hardware.cpuPowerCommand != null) {
            SHELL_HARDWARE_CPU_POWER_CMD = config.mine.desktop.hardware.cpuPowerCommand;
        };
    };
    systemInformationCommand = script {
        name = "shell-system-information";
        file = ./scripts/system-information.sh;
        inputs = [
            pkgs.coreutils
            pkgs.fastfetch
        ];
    };
    menuCommand = script {
        name = "shell-menu";
        file = ./scripts/menu.sh;
        inputs = [
            pkgs.bottom
            systemInformationCommand
            config.programs.ghostty.package
            pkgs.hyprland
        ];
        env.SHELL_MENU_TERMINAL_DEFAULT = lib.getExe config.programs.ghostty.package;
    };
    networkListener = script {
        name = "shell-network-listener";
        file = ./scripts/network-listener.sh;
        env = popupHelpers;
        inputs = [
            desktopTheme
            monitorTopology
            pkgs.coreutils
            pkgs.findutils
            pkgs.gawk
            pkgs.gnugrep
            pkgs.iproute2
            pkgs.iwd
            pkgs.jq
            pkgs.rofi
            pkgs.systemd
        ];
    };
    powerStatus = script {
        name = "shell-power-status";
        file = ./scripts/power-status.sh;
        inputs = [
            pkgs.coreutils
            pkgs.gawk
            pkgs.jq
            pkgs.systemd
        ];
    };
    workspaceCommand = script {
        name = "shell-workspace";
        file = ./scripts/workspace.sh;
        inputs = [
            pkgs.coreutils
            pkgs.hyprland
            pkgs.jq
        ];
        env.SHELL_WORKSPACE_UI_CONFIRM = lib.getExe uiConfirm;
    };
    # Helpers reach the QML through PATH, not store paths embedded in sources.
    extensionPackages =
        if config.mine.desktop.audio.extension == null then
            [ ]
        else
            config.mine.desktop.audio.extension.packages;
    shellPath = lib.makeBinPath (
        [
            audioCommand
            bluetoothCommand
            desktopTheme
            hardwareStatus
            menuCommand
            monitorTopology
            networkListener
            powerStatus
            uiKill
            uiPower
            workspaceCommand
            pkgs.coreutils
            pkgs.pipewire
        ]
        ++ extensionPackages
    );
in
{
    options.mine.desktop.audio.extension = lib.mkOption {
        type = lib.types.nullOr (
            lib.types.submodule {
                options = {
                    qml = lib.mkOption {
                        type = lib.types.path;
                        description = ''
                            Directory of QML and JavaScript sources merged into the
                            desktop shell configuration. `AudioExtension.qml` in this
                            directory is the entry point the audio popup renders below
                            its PipeWire sections.
                        '';
                    };
                    packages = lib.mkOption {
                        type = lib.types.listOf lib.types.package;
                        default = [ ];
                        description = ''
                            Packages added to the desktop shell's PATH for the
                            extension's helper commands.
                        '';
                    };
                };
            }
        );
        default = null;
        description = ''
            Optional audio popup extension for a mixer other than PipeWire. When
            set, the popup renders the supplied component below its PipeWire
            sections and the shell PATH gains the helper packages. When null the
            popup is unchanged.
        '';
    };

    options.mine.desktop.shell = {
        configPath = lib.mkOption {
            type = lib.types.path;
            readOnly = true;
            description = ''
                Directory the shell sources are assembled into. A Quickshell IPC
                call selects its instance by the directory the instance was
                launched from, so a consumer outside this module addresses the
                running bar through this path.
            '';
        };
    };

    options.mine.desktop.hardware = {
        extraPackages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = ''
                Packages added to the hardware helper's PATH. Use this to
                supply an optional sensor tool the default backend probes for,
                such as liquidctl for a USB AIO cooler.
            '';
        };
        coolingCommand = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
                Executable that reports the cooler's fan and pump speeds when
                the default hwmon and liquidctl scan cannot name them. It
                prints `cpu_fan_rpm=<n>` and `aio_pump_rpm=<n>`, one per line,
                and any value it omits is left unavailable. Supply an absolute
                executable path, for example `lib.getExe` of a package or a
                store path to a script.
            '';
        };
        cpuPowerCommand = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
                Executable that prints the CPU package power in watts when
                hwmon and RAPL cannot be read, for example because the energy
                counter is root-only. Supply an absolute executable path.
            '';
        };
    };

    config = {
        mine.desktop.shell.configPath = shellConfig.qml;

        home.packages = [
            audioCommand
            bluetoothCommand
            hardwareStatus
            menuCommand
            networkListener
            pinentryQuickshell
            powerStatus
            workspaceCommand
            pkgs.quickshell
        ];

        systemd.user.services = {
            quickshell = {
                Unit = {
                    Description = "Quickshell desktop bar";
                    After = [ "graphical-session.target" ];
                    PartOf = [ "graphical-session.target" ];
                };
                Service = {
                    ExecStart = "${lib.getExe pkgs.quickshell} --no-duplicate --path ${shellConfig.qml}/bar.qml";
                    Environment = [
                        "PATH=${shellPath}"
                        "SHELL_TOKENS=${shellConfig.tokens}"
                    ];
                    Restart = "on-failure";
                    RestartSec = 2;
                };
                Install.WantedBy = [ "graphical-session.target" ];
            };

            # iwd and BlueZ power every radio on at startup, so the last choice
            # the bar recorded is applied before anything reads bar state.
            shell-wifi-power = {
                Unit = {
                    Description = "Restore the remembered Wi-Fi radio state";
                    After = [ "graphical-session.target" ];
                    Before = [ "quickshell.service" ];
                    PartOf = [ "graphical-session.target" ];
                };
                Service = {
                    Type = "oneshot";
                    ExecStart = "${lib.getExe networkListener} restore";
                };
                Install.WantedBy = [ "graphical-session.target" ];
            };

            shell-bluetooth-power = {
                Unit = {
                    Description = "Restore the remembered Bluetooth radio state";
                    After = [ "graphical-session.target" ];
                    Before = [ "quickshell.service" ];
                    PartOf = [ "graphical-session.target" ];
                };
                Service = {
                    Type = "oneshot";
                    ExecStart = "${lib.getExe bluetoothCommand} restore";
                };
                Install.WantedBy = [ "graphical-session.target" ];
            };
        };

        xdg.configFile."quickshell/desktop".source = shellConfig.qml;
    };
}
