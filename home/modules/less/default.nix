{ config, lib, ... }:
{
    programs.less.enable = true;
    programs.zsh.shellAliases = {
        less = "less -R --quit-if-one-screen";
    };

    home.sessionVariables = {
        LESSHISTFILE = "${config.xdg.stateHome}/less/history";
        PAGER = lib.mkDefault "less -R --quit-if-one-screen";
    };
}
