{
    config,
    lib,
    osConfig ? { },
    pkgs,
    ...
}:
let
    monitorTopology = import ./monitor-topology.nix { inherit pkgs; };
    yubikey = osConfig.mine.sessionLock.yubikey.enable or false;
    shellConfig = import ./quickshell/config.nix { inherit config lib pkgs; };
    lockLauncher = pkgs.writeShellApplication {
        name = "shell-lock-launch";
        runtimeInputs = [
            pkgs.quickshell
            monitorTopology
        ];
        runtimeEnv = {
            SHELL_LOCK_QML = "${shellConfig.qml}/lock.qml";
            SHELL_LOCK_YUBIKEY = if yubikey then "1" else "0";
            SHELL_TOKENS = shellConfig.tokens;
        };
        text = builtins.readFile ./quickshell/scripts/lock-launch.sh;
    };
    lockCommand = pkgs.writeShellApplication {
        name = "shell-lock";
        runtimeInputs = [ pkgs.systemd ];
        text = builtins.readFile ./quickshell/scripts/lock.sh;
    };
in
{
    home.packages = [ lockCommand ];

    systemd.user.services.shell-lock = {
        Unit = {
            Description = "Quickshell session lock";
            After = [ "graphical-session.target" ];
            # Own the screen before any other session surface appears.
            Before = [
                "desktop-theme.service"
                "quickshell.service"
            ];
            PartOf = [ "graphical-session.target" ];
            # Keep a running lock across a switch that rewrites the unit.
            X-SwitchMethod = "keep-old";
        };
        Service = {
            Type = "simple";
            ExecStart = lib.getExe lockLauncher;
            # A crash re-locks; a clean exit is a successful unlock.
            Restart = "on-failure";
            RestartSec = 1;
        };
    };

    # sd-switch starts every wanted unit on each switch. Enabling from the data
    # directory keeps start ordering while hiding the wants link from sd-switch.
    xdg.dataFile."systemd/user/graphical-session.target.wants/shell-lock.service".source =
        config.xdg.configFile."systemd/user/shell-lock.service".source;
}
