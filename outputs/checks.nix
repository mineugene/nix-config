{
    self,
    nixpkgs,
    home-manager,
    publicLib,
    system,
    pkgsConfig,
    publicHomeModules,
    nixosModulePaths,
    packages,
}:
let
    pkgs = nixpkgs.legacyPackages.${system};
    pinentryPackage = import ../overlays/pinentry-quickshell/package.nix { pkgs = pkgs; };

    defaultHostConfig = {
        inherit system;
        isWsl = false;
        users = { };
    };

    mkHomeConfiguration =
        hostConfig: modules:
        home-manager.lib.homeManagerConfiguration {
            pkgs = import nixpkgs ({ inherit (hostConfig) system; } // pkgsConfig);
            inherit modules;
            extraSpecialArgs = { inherit hostConfig; };
        };

    mkModuleFixture =
        username: modules:
        mkHomeConfiguration defaultHostConfig (
            modules
            ++ [
                {
                    home.username = username;
                    home.homeDirectory = "/home/${username}";
                    home.stateVersion = "25.11";
                }
            ]
        );

    publicModuleConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.shared
        publicHomeModules.azure-artifacts-credprovider
        publicHomeModules.copilot
        publicHomeModules.docker
        publicHomeModules.dotnet
        publicHomeModules.go
        publicHomeModules.jj
        publicHomeModules.nodejs
        publicHomeModules.pi
        publicHomeModules.python
        publicHomeModules.rtk
        publicHomeModules.rust
        publicHomeModules.yubikey-touch-notify
        {
            home.username = "public-module-check";
            home.homeDirectory = "/home/public-module-check";
            programs.azure-artifacts-credprovider.enable = true;
        }
    ];

    gitModuleConfiguration = mkModuleFixture "git-module-check" [ publicHomeModules.git ];

    tmuxModuleConfiguration = mkModuleFixture "tmux-module-check" [
        publicHomeModules.fzf
        publicHomeModules.git
        publicHomeModules.tmux
        publicHomeModules.zsh
    ];

    yaziModuleConfiguration = mkModuleFixture "yazi-module-check" [ publicHomeModules.yazi ];

    batCompletionConfiguration = mkModuleFixture "bat-completion-check" [
        publicHomeModules.bat
        publicHomeModules.zsh
        {
            programs.fzf.enable = true;
            programs.git.enable = true;
            programs.tmux.enable = true;
        }
    ];

    graphifyConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.graphify
        {
            home.username = "graphify-check";
            home.homeDirectory = "/home/graphify-check";
            home.stateVersion = "25.11";
            home.packages = [
                (pkgs.python3.withPackages (ps: [ ps.debugpy ]))
            ];
            programs.graphify = {
                enable = true;
                package = pkgs.graphify.overridePythonAttrs (old: {
                    dependencies =
                        old.dependencies
                        ++ old.optional-dependencies.openai
                        ++ old.optional-dependencies.watch
                        ++ [ pkgs.python3Packages.tree-sitter-grammars.tree-sitter-hcl ];
                });
            };
        }
    ];

    yubikeyTouchNotifyConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.yubikey-touch-notify
        {
            _module.args.osConfig.programs.yubikey-touch-detector.enable = true;
            home.username = "yubikey-touch-notify-check";
            home.homeDirectory = "/home/yubikey-touch-notify-check";
            home.stateVersion = "25.11";
        }
    ];

    hyprlandModuleConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.hyprland
        {
            _module.args.osConfig.services.power-profiles-daemon.enable = true;
            home.username = "hyprland-module-check";
            home.homeDirectory = "/home/hyprland-module-check";
            home.stateVersion = "25.11";
        }
    ];

    hyprlandExtensionConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.hyprland
        {
            home.username = "hyprland-extension-check";
            home.homeDirectory = "/home/hyprland-extension-check";
            home.stateVersion = "25.11";
            mine.desktop.audio.extension = {
                qml = ../tests/integration/doubles/quickshell/audio-extension;
                packages = [ pkgs.jq ];
            };
        }
    ];

    hyprlandActivationConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.hyprland
        {
            home.username = "hyprland-activation-check";
            home.homeDirectory = "/home/hyprland-activation-check";
            home.stateVersion = "25.11";
            mine.desktop.hyprland.reloadOnActivation = true;
        }
    ];

    hyprlandHdrModuleConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.hyprland
        {
            home.username = "hyprland-hdr-module-check";
            home.homeDirectory = "/home/hyprland-hdr-module-check";
            home.stateVersion = "25.11";
            mine.desktop.display.monitors = [
                {
                    output = "DP-1";
                    width = 3840;
                    height = 2160;
                    refreshHz = 119.88;
                    scale = 1.0;
                }
                {
                    output = "DP-2";
                    width = 1920;
                    height = 1080;
                    refreshHz = 60.00;
                    scale = 1.0;
                    cm = "hdr";
                    sdrSaturation = 1.05;
                    sdrMinLuminance = 0.005;
                    sdrMaxLuminance = 250;
                }
            ];
        }
    ];

    gettyLaunchConfiguration = mkHomeConfiguration defaultHostConfig [
        publicHomeModules.hyprland
        {
            home.username = "getty-launch-check";
            home.homeDirectory = "/home/getty-launch-check";
            home.stateVersion = "25.11";
            programs.zsh.enable = true;
            mine.desktop.hyprland.launchFromTty = true;
        }
    ];

    preCommitCheck =
        let
            zshSyntax = pkgs.writeShellApplication {
                name = "check-zsh";
                runtimeInputs = [ pkgs.zsh ];
                text = builtins.readFile ../tests/utility/check-zsh.sh;
            };
        in
        publicLib.mkPreCommit {
            inherit pkgs system;
            src = self;
            extraHooks = {
                stylua = {
                    enable = true;
                    name = "stylua";
                    package = pkgs.stylua;
                    entry = "${pkgs.stylua}/bin/stylua --check";
                    files = "\\.lua$";
                };
                ruff = {
                    enable = true;
                    name = "ruff";
                    package = pkgs.ruff;
                    entry = "${pkgs.ruff}/bin/ruff check";
                    files = "\\.py$";
                };
                ruff-format = {
                    enable = true;
                    name = "ruff format";
                    package = pkgs.ruff;
                    entry = "${pkgs.ruff}/bin/ruff format --check";
                    files = "\\.py$";
                };
                zsh-syntax = {
                    enable = true;
                    name = "zsh syntax";
                    entry = nixpkgs.lib.getExe zshSyntax;
                    files = "(\\.zsh$|^home/modules/zsh/widgets/)";
                };
            };
        };

    boundaryCheck = pkgs.runCommandLocal "public-boundary-check" {
        nativeBuildInputs = [
            pkgs.coreutils
            pkgs.gitleaks
        ];
        src = self;
    } (builtins.readFile ../tests/unit/specs/public-boundary/public-boundary.sh);

    hyprlandLuaCheck = import ../tests/integration/specs/hyprland-lua {
        inherit pkgs;
        configuredMonitor =
            hyprlandHdrModuleConfiguration.config.xdg.configFile."hypr/generated/monitor.lua".source;
        hyprlandFiles = hyprlandModuleConfiguration.config.xdg.configFile;
    };

    monitorTopologyCheck =
        let
            monitorTopologyPackage = builtins.head (
                builtins.filter (
                    package: nixpkgs.lib.getName package == "monitor-topology"
                ) hyprlandModuleConfiguration.config.home.packages
            );
        in
        import ../tests/integration/specs/monitor-topology {
            inherit pkgs;
            monitorTopology = nixpkgs.lib.getExe monitorTopologyPackage;
            monitorTopologyService = hyprlandModuleConfiguration.config.systemd.user.services.monitor-topology;
        };

    desktopThemeCheck = import ../tests/integration/specs/desktop-theme {
        inherit pkgs;
        homePackages = hyprlandModuleConfiguration.config.home.packages;
        defaultMode = hyprlandModuleConfiguration.config.mine.desktop.theme.defaultMode;
    };

    hypridleCheck = import ../tests/unit/specs/hypridle {
        inherit pkgs;
        hypridleConfig = hyprlandModuleConfiguration.config.xdg.configFile."hypr/hypridle.conf".source;
    };

    rofiCheck = import ../tests/integration/specs/rofi {
        inherit pkgs;
        homePackages = hyprlandModuleConfiguration.config.home.packages;
    };

    hyprlandActivationCheck = import ../tests/integration/specs/hyprland-activation {
        inherit pkgs;
        activation = hyprlandActivationConfiguration.config.home.activation;
        defaultActivation = hyprlandModuleConfiguration.config.home.activation;
        reloadScript = ../home/modules/hyprland/scripts/reload-hyprland.sh;
    };

    gettyAutologinCheck = import ../tests/integration/specs/getty-autologin {
        inherit pkgs;
        nixosSystem = nixpkgs.lib.nixosSystem;
        gettyAutologinModule = nixosModulePaths.getty-autologin;
        loginGuard = gettyLaunchConfiguration.config.programs.zsh.loginExtra;
    };

    fastfetchCheck = import ../tests/integration/specs/fastfetch {
        inherit pkgs;
        nixosSystem = nixpkgs.lib.nixosSystem;
        hyprlandModule = nixosModulePaths.hyprland;
    };

    fido2Check = import ../tests/integration/specs/fido2 {
        inherit pkgs;
        nixosSystem = nixpkgs.lib.nixosSystem;
        fido2Module = nixosModulePaths.fido2;
    };

    posixShellCheck = publicLib.mkPosixShellCheck {
        inherit pkgs;
        src = self;
    };

    runtimeBoundaryCheck = import ../tests/unit/specs/runtime-boundary {
        inherit pkgs;
        src = self;
    };

    tmuxScriptsCheck = import ../tests/integration/specs/tmux-scripts {
        inherit pkgs;
        homePackages = tmuxModuleConfiguration.config.home.packages;
        tmuxSessionSwitcher =
            tmuxModuleConfiguration.config.xdg.configFile."zsh/widgets/tmux-session-switcher".source;
    };

    gitScriptsCheck = import ../tests/integration/specs/git-scripts {
        inherit pkgs;
        homePackages = gitModuleConfiguration.config.home.packages;
    };

    graphifyCheck = import ../tests/integration/specs/graphify {
        inherit pkgs;
        homePath = graphifyConfiguration.config.home.path;
        graphify = builtins.head (
            builtins.filter (
                package: (package.pname or "") == "graphify-cli"
            ) graphifyConfiguration.config.home.packages
        );
    };

    yubikeyTouchNotifyCheck = import ../tests/integration/specs/yubikey-touch-notify {
        inherit pkgs;
        homePackages = yubikeyTouchNotifyConfiguration.config.home.packages;
        userService = yubikeyTouchNotifyConfiguration.config.systemd.user.services.yubikey-touch-notify;
    };

    batCompletionCheck = import ../tests/integration/specs/bat-completion {
        inherit pkgs;
        zshrc = pkgs.writeText "bat-completion-zshrc" (
            batCompletionConfiguration.config.home.file.".config/zsh/.zshrc".text
        );
    };

    yaziCheck = import ../tests/integration/specs/yazi {
        inherit pkgs;
        yazi = yaziModuleConfiguration.config.programs.yazi;
        yaziTheme = yaziModuleConfiguration.config.xdg.configFile."yazi/theme.toml".source;
        yaziSettings = yaziModuleConfiguration.config.xdg.configFile."yazi/yazi.toml".source;
        yaziInit = yaziModuleConfiguration.config.xdg.configFile."yazi/init.lua".text;
    };

    quickshellCheck = import ../tests/integration/specs/quickshell {
        inherit pkgs;
        qmlLint = publicLib.qmlLint;
        shellConfig = hyprlandModuleConfiguration.config.xdg.configFile."quickshell/desktop".source;
        extensionShellConfig =
            hyprlandExtensionConfiguration.config.xdg.configFile."quickshell/desktop".source;
        extensionShellService = hyprlandExtensionConfiguration.config.systemd.user.services.quickshell;
        shellService = hyprlandModuleConfiguration.config.systemd.user.services.quickshell;
        lockService = hyprlandModuleConfiguration.config.systemd.user.services.shell-lock;
        lockEnable =
            hyprlandModuleConfiguration.config.xdg.dataFile."systemd/user/graphical-session.target.wants/shell-lock.service".source;
        pamModule = ../nixos/modules/hyprland/default.nix;
    };

    pinentryCheck = import ../tests/integration/specs/pinentry {
        inherit pkgs;
        pinentry = pkgs.lib.getExe pinentryPackage;
        shellConfig = hyprlandModuleConfiguration.config.xdg.configFile."quickshell/desktop".source;
        waitHelpers = ../tests/utility/wait.sh;
    };

    mkPiSandbox =
        extra:
        mkModuleFixture "pi-sandbox-check" [
            publicHomeModules.pi-sandbox
            {
                programs.pi-sandbox = {
                    enable = true;
                    command = [
                        "bash"
                        "-c"
                    ];
                    packages = [
                        pkgs.bash
                        pkgs.busybox
                        pkgs.coreutils
                        pkgs.git
                        pkgs.gnugrep
                    ];
                    readOnlyPaths = [ "/tmp/pi-sandbox-check/ro" ];
                    readWritePaths = [ "/tmp/pi-sandbox-check/rw" ];
                    blockedPaths = [
                        "/home/pi-sandbox-check/.ssh"
                        "/run/secrets"
                        "/tmp/pi-sandbox-check/blocked"
                        "/tmp/pi-sandbox-check/ro-blocked"
                    ];
                    environment.set.PI_SANDBOX_SET = "set-value";
                }
                // extra;
            }
        ];
    piSandboxLauncher =
        configuration:
        nixpkgs.lib.getExe (
            builtins.head (
                builtins.filter (
                    package: nixpkgs.lib.getName package == "pi-sandbox"
                ) configuration.config.home.packages
            )
        );
    piSandboxCheck = import ../tests/integration/specs/pi-sandbox {
        inherit pkgs;
        launcher = piSandboxLauncher (mkPiSandbox { });
        proxyLauncher = piSandboxLauncher (mkPiSandbox {
            egress.proxySocket = "/tmp/pi-sandbox-check/proxy.sock";
        });
        copyLauncher = piSandboxLauncher (mkPiSandbox {
            throwawayFiles = [
                "/tmp/pi-sandbox-check/secrets/auth.json"
                "/tmp/pi-sandbox-check/secrets/missing.json"
            ];
        });
        blockedCopyLauncher = piSandboxLauncher (mkPiSandbox {
            throwawayFiles = [ "/tmp/pi-sandbox-check/blocked/secret" ];
        });
        defaultLauncher = piSandboxLauncher (mkPiSandbox {
            blockedPaths = [ ];
            readOnlyPaths = [ ];
            readWritePaths = [ ];
        });
    };
in
let
    checks = {
        boundary = boundaryCheck;
        hyprland-lua = hyprlandLuaCheck;
        hyprland-activation = hyprlandActivationCheck;
        monitor-topology = monitorTopologyCheck;
        getty-autologin = gettyAutologinCheck;
        fastfetch = fastfetchCheck;
        fido2 = fido2Check;
        posix-shell = posixShellCheck;
        runtime-boundary = runtimeBoundaryCheck;
        tmux-scripts = tmuxScriptsCheck;
        git-scripts = gitScriptsCheck;
        graphify = graphifyCheck;
        pi-settings = import ../tests/unit/specs/pi-settings { inherit pkgs; };
        pi-sandbox = piSandboxCheck;
        source-helpers = import ../tests/unit/specs/source-helpers { inherit pkgs; };
        yubikey-touch-notify = yubikeyTouchNotifyCheck;
        hypridle = hypridleCheck;
        desktop-theme = desktopThemeCheck;
        bat-completion = batCompletionCheck;
        yazi = yaziCheck;
        quickshell = quickshellCheck;
        pinentry = pinentryCheck;
        shell-scripts = import ../tests/integration/specs/hyprland-shell { inherit pkgs; };
        rofi = rofiCheck;
        home-public-modules = publicModuleConfiguration.activationPackage;
        pre-commit = preCommitCheck;
        module-compatibility = import ../tests/integration/specs/module-compatibility {
            inherit
                nixpkgs
                home-manager
                system
                pkgsConfig
                publicHomeModules
                nixosModulePaths
                ;
        };
        home-activation = import ../tests/integration/specs/home-activation {
            inherit
                nixpkgs
                home-manager
                system
                pkgsConfig
                publicHomeModules
                ;
        };
        fonts = import ../tests/integration/specs/fonts {
            inherit pkgs;
            inherit (packages) iosevka-ss04 iosevka-ss04-nf;
        };
        inherit (packages)
            gitleaks
            iosevka-ss04
            iosevka-ss04-nf
            yubikey-touch-detector
            ;
    };
    fontChecks = [
        "fonts"
        "iosevka-ss04"
        "iosevka-ss04-nf"
    ];
in
checks
// {
    # Font checks fetch prebuilt Iosevka releases; keep them out of the quick gate.
    fast = pkgs.linkFarm "fast-checks" (builtins.removeAttrs checks fontChecks);
}
