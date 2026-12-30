inputs@{
    self,
    nixpkgs,
    home-manager,
    ...
}:
let
    system = "x86_64-linux";

    publicOverlay = nixpkgs.lib.composeManyExtensions [
        (import ../overlays)
        inputs.rust-overlay.overlays.default
    ];

    modulePaths = {
        azure-artifacts-credprovider = ../home/modules/azure-artifacts-credprovider;
        bat = ../home/modules/bat;
        bottom = ../home/modules/bottom;
        copilot = ../home/modules/copilot;
        docker = ../home/modules/docker;
        dotnet = ../home/modules/dotnet;
        fd = ../home/modules/fd;
        fzf = ../home/modules/fzf;
        git = ../home/modules/git;
        git-ignore = ../home/modules/git-ignore;
        glow = ../home/modules/glow;
        go = ../home/modules/go;
        gpg = ../home/modules/gpg;
        graphify = ../home/modules/graphify;
        hyprland = ../home/modules/hyprland;
        jj = ../home/modules/jj;
        less = ../home/modules/less;
        lsd = ../home/modules/lsd;
        neovim = ../home/modules/neovim;
        nixfmt = ../home/modules/nixfmt;
        nodejs = ../home/modules/nodejs;
        pi-sandbox = ../home/modules/pi-sandbox;
        python = ../home/modules/python;
        rsync = ../home/modules/rsync;
        rtk = ../home/modules/rtk;
        rust = ../home/modules/rust;
        ssh = ../home/modules/ssh;
        starship = ../home/modules/starship;
        tmux = ../home/modules/tmux;
        vim = ../home/modules/vim;
        yazi = ../home/modules/yazi;
        yubikey-touch-notify = ../home/modules/yubikey-touch-notify;
        zoxide = ../home/modules/zoxide;
    };

    nixosModulePaths = {
        base = ../nixos/modules/base;
        docker = ../nixos/modules/docker;
        fido2 = ../nixos/modules/fido2;
        getty-autologin = ../nixos/modules/getty-autologin;
        hyprland = ../nixos/modules/hyprland;
        hyprland-nvidia = ../nixos/modules/hyprland-nvidia;
        iwd-networkd = ../nixos/modules/iwd-networkd;
        nix-gc = ../nixos/modules/nix-gc;
        openxlr = {
            imports = [
                inputs.openxlr.nixosModules.default
                ../nixos/modules/openxlr
                (
                    { pkgs, lib, ... }:
                    let
                        openxlrPkgs = nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
                    in
                    {
                        # Upstream's package file reads the deprecated
                        # `xorg.xprop` and `mingwW64` aliases, which nixpkgs
                        # warns about on evaluation. `.override` would force
                        # the original package first, so call the file
                        # directly. The priority sits above upstream's
                        # `mkDefault` so a host can still replace the package.
                        services.openxlr.package = lib.mkOverride 900 (
                            openxlrPkgs.callPackage (inputs.openxlr.outPath + "/packaging/nix/package.nix") {
                                xorg = {
                                    xprop = openxlrPkgs.xprop;
                                };
                                pkgsCross = openxlrPkgs.pkgsCross // {
                                    mingwW64 = openxlrPkgs.pkgsCross."mingw-msvcrt-x86_64";
                                };
                                sourceCommit = inputs.openxlr.rev or null;
                                dirtySource = !(inputs.openxlr ? rev);
                            }
                        );
                    }
                )
            ];
        };
        openrgb = ../nixos/modules/openrgb;
        yubikey = ../nixos/modules/yubikey;
        zfs = ../nixos/modules/zfs;
    };

    publicHomeModules = modulePaths // {
        pi =
            {
                config,
                lib,
                pkgs,
                ...
            }:
            import ../home/modules/pi {
                inherit config lib pkgs;
                piDevConfig = inputs.pi-dev-config;
            };
        zsh =
            {
                config,
                lib,
                pkgs,
                ...
            }:
            import ../home/modules/zsh {
                inherit config lib pkgs;
                zshGitEscapeMagicSrc = inputs.zsh-git-escape-magic;
                zshGitIgnoreSrc = inputs.zsh-git-ignore;
            };

        shared =
            {
                config,
                lib,
                pkgs,
                ...
            }:
            import ../home/users/shared/main.nix {
                inherit config lib pkgs;
                publicModules = publicHomeModules;
            };
        default = publicHomeModules.shared;
    };

    # Unfree packages the exported modules pull in, so consumers can merge this
    # into their own nixpkgs allowUnfreePredicate instead of rediscovering it.
    # rtk upstream relicensed to BSL-1.1 alongside Apache-2.0 in 1.0.0, so
    # nixpkgs refuses the package the rtk module requires.
    allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) [ "rtk" ];

    pkgsConfig = {
        overlays = [ publicOverlay ];
        config.allowUnfreePredicate = allowUnfreePredicate;
    };

    packages.${system} =
        let
            pkgs = import nixpkgs ({ inherit system; } // pkgsConfig);
        in
        {
            gitleaks = pkgs.gitleaks;
            iosevka-ss04 = pkgs.iosevka-ss04;
            iosevka-ss04-nf = pkgs.iosevka-ss04-nf;
            pinentry-quickshell = import ../overlays/pinentry-quickshell/package.nix { inherit pkgs; };
            yubikey-touch-detector = pkgs.yubikey-touch-detector;
        };

    publicLib = import ../lib { preCommitHooks = inputs.pre-commit-hooks; };

    checks.${system} = import ./checks.nix {
        inherit
            self
            nixpkgs
            home-manager
            system
            pkgsConfig
            publicHomeModules
            nixosModulePaths
            publicLib
            ;
        packages = packages.${system};
    };

    devShells.${system}.default =
        let
            pkgs = nixpkgs.legacyPackages.${system};
            preCommitCheck = checks.${system}.pre-commit;
        in
        pkgs.mkShell {
            name = "nix-config";
            packages = [
                pkgs.coreutils
                pkgs.curl
                pkgs.dash
                pkgs.gawk
                pkgs.gnused
                pkgs.jq
                pkgs.just
                pkgs.nixd
                pkgs.shellcheck
            ]
            ++ preCommitCheck.enabledPackages;
            inherit (preCommitCheck) shellHook;
        };
in
{
    inherit
        checks
        devShells
        packages
        ;

    homeModules = publicHomeModules;
    lib = publicLib // {
        inherit allowUnfreePredicate;
    };
    nixosModules = nixosModulePaths;
    overlays.default = publicOverlay;
}
