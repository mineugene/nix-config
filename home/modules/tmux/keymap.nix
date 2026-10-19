{
    programs.tmux.extraConfig = builtins.readFile ./config/keymap.conf;
}
