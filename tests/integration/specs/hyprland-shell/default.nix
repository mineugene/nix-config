{ pkgs }:
let
    mkScript =
        { name, src }:
        pkgs.writeShellApplication {
            inherit name;
            runtimeInputs = [
                pkgs.coreutils
                pkgs.gawk
                pkgs.gnugrep
                pkgs.jq
            ];
            text = builtins.readFile src;
        };
    hardwareStatus = mkScript {
        name = "shell-hardware-status";
        src = ../../../../home/modules/hyprland/quickshell/scripts/hardware-status.sh;
    };
    runtimeScripts =
        map
            (
                script:
                mkScript {
                    inherit (script) name;
                    src = ../../../../home/modules/hyprland/quickshell/scripts + "/${script.source}.sh";
                }
            )
            [
                {
                    name = "shell-audio";
                    source = "audio";
                }
                {
                    name = "shell-bluetooth";
                    source = "bluetooth";
                }
                {
                    name = "shell-network-listener";
                    source = "network-listener";
                }
                {
                    name = "shell-power-status";
                    source = "power-status";
                }
            ];
in
pkgs.runCommandLocal "shell-runtime-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.dash
        pkgs.findutils
        pkgs.gawk
        pkgs.gnused
        pkgs.jq
        pkgs.python3
        hardwareStatus
    ]
    ++ runtimeScripts;
    SCAN_LIFECYCLE_LIB = ../../../../home/modules/hyprland/quickshell/scripts/scan-lifecycle.sh;
    RADIO_POWER_LIB = ../../../../home/modules/hyprland/quickshell/scripts/radio-power.sh;
    THEMED_ROFI_LIB = ../../../../home/modules/hyprland/rofi/lib/themed-rofi.sh;
    hardwareStatusCommand = pkgs.lib.getExe hardwareStatus;
    commonHelpers = ./common.sh;
    hardwareCommon = ./hardware-common.sh;
    networkCommon = ./network-common.sh;
    waitHelpers = ../../../utility/wait.sh;
    specs = builtins.concatStringsSep " " (
        map (spec: "${spec}") [
            ./bluetooth-status.sh
            ./bluetooth-devices.sh
            ./bluetooth-actions.sh
            ./hardware-core.sh
            ./hardware-extra.sh
            ./network-radio.sh
            ./network-list.sh
            ./audio.sh
            ./power.sh
        ]
    );
} (builtins.readFile ./run.sh)
