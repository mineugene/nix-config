{
    pkgs,
    pinentry,
    shellConfig,
    waitHelpers,
}:
pkgs.runCommandLocal "pinentry-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.dash
        pkgs.gnugrep
        pkgs.python3
        pkgs.quickshell
    ];
    inherit
        pinentry
        shellConfig
        waitHelpers
        ;
    protocolTest = ./pinentry-protocol-test.py;
    socketTest = ./pinentry-socket.sh;
    socketTestSource = ./pinentry-socket-test.qml;
} (builtins.readFile ./pinentry-check.sh)
