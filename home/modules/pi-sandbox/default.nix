{
    config,
    lib,
    pkgs,
    ...
}:
let
    cfg = config.programs.pi-sandbox;
    homeDir = config.home.homeDirectory;

    defaultBlockedPaths = [
        "${homeDir}/.ssh"
        "${homeDir}/.gnupg"
        "${homeDir}/.config/gnupg"
        "${homeDir}/.config/sops"
        "${homeDir}/.sops.yaml"
        "${homeDir}/.config/tea"
        "${homeDir}/.local/share/tea"
        "/run/secrets"
        "/run/user"
        "/run/dbus"
        "/run/systemd"
        "/tmp/.X11-unix"
        "/nix/var/nix/daemon-socket/socket"
    ];

    newlineList = values: lib.concatStringsSep "\n" values;

    launcher = pkgs.writeShellApplication {
        name = "pi-sandbox";
        runtimeInputs = [
            pkgs.bash
            pkgs.bubblewrap
            pkgs.coreutils
            pkgs.findutils
            pkgs.git
            pkgs.socat
        ];
        runtimeEnv = {
            PI_SANDBOX_COMMAND = newlineList cfg.command;
            PI_SANDBOX_PACKAGES_PATH = lib.makeBinPath cfg.packages;
            PI_SANDBOX_READ_ONLY = newlineList cfg.readOnlyPaths;
            PI_SANDBOX_READ_WRITE = newlineList cfg.readWritePaths;
            PI_SANDBOX_BLOCKED = newlineList cfg.blockedPaths;
            PI_SANDBOX_THROWAWAY = newlineList cfg.throwawayFiles;
            PI_SANDBOX_PASS_THROUGH = newlineList cfg.environment.passThrough;
            PI_SANDBOX_ENV_SET = lib.concatStringsSep "\n" (
                lib.mapAttrsToList (name: value: "${name}\t${value}") cfg.environment.set
            );
            PI_SANDBOX_PROXY_SOCKET = if cfg.egress.proxySocket == null then "" else cfg.egress.proxySocket;
            PI_SANDBOX_PROXY_PORT = toString cfg.egress.proxyPort;
            PI_SANDBOX_SOCAT = lib.getExe pkgs.socat;
            PI_SANDBOX_SHELL = "${pkgs.bash}/bin/bash";
        };
        text = builtins.readFile ./scripts/pi-sandbox.sh;
        # Nameref assignment is not visible to ShellCheck.
        excludeShellChecks = [
            "SC2034"
            "SC2154"
            "SC2016"
        ];
    };

    allPaths =
        cfg.readOnlyPaths
        ++ cfg.readWritePaths
        ++ cfg.blockedPaths
        ++ cfg.throwawayFiles
        ++ lib.optional (cfg.egress.proxySocket != null) cfg.egress.proxySocket;
in
{
    options.programs.pi-sandbox = {
        enable = lib.mkEnableOption "the Pi sandbox launcher";

        command = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ "pi" ];
            description = "Command argv run inside the sandbox.";
        };

        packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            description = "Packages whose binaries are added to the sandbox PATH.";
        };

        readOnlyPaths = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Host paths mounted read-only at the same path.";
        };

        readWritePaths = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Host paths mounted read-write at the same path.";
        };

        blockedPaths = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Host paths hidden from the sandbox and refused when exposed by a mount or working directory. Values add to the built-in list.";
        };

        throwawayFiles = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Host files copied to the same path in the sandbox. The copy is writable and discarded on exit; the host file is never written. A missing file is skipped.";
        };

        environment.passThrough = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
                "TERM"
                "LANG"
                "LC_ALL"
                "LC_COLLATE"
                "TZ"
                "COLORTERM"
            ];
            description = "Host environment variable names copied into the sandbox when set.";
        };

        environment.set = lib.mkOption {
            type = lib.types.attrsOf (
                lib.types.addCheck lib.types.str (value: !lib.hasInfix "\n" value && !lib.hasInfix "\t" value)
            );
            default = { };
            description = "Environment variables set inside the sandbox.";
        };

        egress = {
            proxySocket = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Host Unix socket of the egress proxy. Null keeps the sandbox fully offline.";
            };

            proxyPort = lib.mkOption {
                type = lib.types.port;
                default = 18080;
                description = "Sandbox loopback port that forwards to the egress proxy socket.";
            };
        };
    };

    config = lib.mkIf cfg.enable {
        assertions = [
            {
                assertion = lib.all (path: lib.hasPrefix "/" path) allPaths;
                message = "programs.pi-sandbox paths must be absolute.";
            }
            {
                assertion = cfg.command != [ ];
                message = "programs.pi-sandbox.command must not be empty.";
            }
        ];

        programs.pi-sandbox.blockedPaths = defaultBlockedPaths;

        home.packages = [ launcher ];
    };
}
