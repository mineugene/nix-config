{ pkgs, ... }:
{
    home.packages = with pkgs; [
        delve
        go
        gofumpt
        gopls
    ];

    home.sessionVariables = {
        # Auto-downloaded toolchains are dynamic ELFs that fail without nix-ld.
        GOTOOLCHAIN = "local";
    };
}
