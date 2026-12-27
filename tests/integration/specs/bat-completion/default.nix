{ pkgs, zshrc }:
pkgs.runCommandLocal "bat-completion-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.zsh
    ];
    inherit zshrc;
    testScript = ./bat-completion.sh;
} (builtins.readFile ./bat-completion.sh)
