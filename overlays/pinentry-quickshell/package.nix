{ pkgs }:
pkgs.writers.writePython3Bin "pinentry" {
    flakeIgnore = [
        "E203"
        "E265"
        "E501"
    ];
} (builtins.readFile ./pinentry.py)
