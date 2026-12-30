{
    pkgs,
    launcher,
    proxyLauncher,
    defaultLauncher,
}:
pkgs.runCommandLocal "pi-sandbox-check" {
    nativeBuildInputs = [
        pkgs.bash
        pkgs.coreutils
        pkgs.git
        pkgs.gnugrep
        pkgs.socat
    ];
    inherit
        launcher
        proxyLauncher
        defaultLauncher
        ;
} (builtins.readFile ./pi-sandbox.sh)
