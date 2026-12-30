{
    pkgs,
    launcher,
    proxyLauncher,
    defaultLauncher,
    copyLauncher,
    blockedCopyLauncher,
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
        copyLauncher
        blockedCopyLauncher
        ;
} (builtins.readFile ./pi-sandbox.sh)
