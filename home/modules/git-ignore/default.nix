{
    config,
    lib,
    ...
}:
{
    programs.zsh.shellAliases = {
        gitignore = "git-ignore";
    };

    # The plugin writes its template cache into the read-only store, so
    # redirect it to a writable XDG path after the plugin loads.
    programs.zsh.initContent = lib.mkOrder 1000 (
        builtins.replaceStrings [ "@dataHome@" ] [ config.xdg.dataHome ] (builtins.readFile ./zsh/init.zsh)
    );
}
