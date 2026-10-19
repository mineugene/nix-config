{ pkgs }:
pkgs.runCommandLocal "pi-settings-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.dash
        pkgs.jq
    ];
    piSettingsTest = ./pi-settings.sh;
    configure = ../../../../home/modules/pi/scripts/configure-settings.sh;
    settingsFilter = ../../../../home/modules/pi/jq/settings.jq;
    declaredFilter = ../../../../home/modules/pi/jq/declared-settings.jq;
} (builtins.readFile ./pi-settings-check.sh)
