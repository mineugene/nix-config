{ pkgs }:
pkgs.runCommandLocal "source-helpers-check" {
    nativeBuildInputs = [
        pkgs.coreutils
        pkgs.dash
        pkgs.git
        pkgs.gnused
    ];
    treeSource = ../../../../home/modules/lsd/scripts/tree.sh;
    previewSource = ../../../../home/modules/fzf/scripts/preview-directory.sh;
    deleteSource = ../../../../home/modules/fzf/scripts/delete-history.sh;
    resolveSource = ../../../../home/modules/starship/scripts/resolve-config.sh;
} (builtins.readFile ./source-helpers.sh)
