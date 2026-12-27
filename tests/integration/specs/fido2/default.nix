{
    pkgs,
    nixosSystem,
    fido2Module,
}:
let
    system = nixosSystem {
        system = pkgs.stdenv.hostPlatform.system;
        modules = [
            fido2Module
            { system.stateVersion = "25.11"; }
        ];
    };
in
pkgs.runCommandLocal "fido2-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnugrep
    ];
    etc = system.config.system.build.etc;
} (builtins.readFile ./fido2.sh)
