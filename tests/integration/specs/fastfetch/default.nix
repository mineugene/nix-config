{
    pkgs,
    nixosSystem,
    hyprlandModule,
}:
let
    system = nixosSystem {
        system = pkgs.stdenv.hostPlatform.system;
        modules = [
            hyprlandModule
            {
                system.stateVersion = "25.11";
                boot.isContainer = true;
                users.users.fastfetch-check.isNormalUser = true;
            }
        ];
    };
in
pkgs.runCommandLocal "fastfetch-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.jq
    ];
    configFile = system.config.environment.etc."xdg/fastfetch/config.jsonc".source;
    hasFastfetch =
        if builtins.elem pkgs.fastfetch system.config.environment.systemPackages then "1" else "0";
    moduleSource = pkgs.writeText "hyprland-module.nix" (
        builtins.readFile ../../../../nixos/modules/hyprland/default.nix
    );
} (builtins.readFile ./fastfetch.sh)
