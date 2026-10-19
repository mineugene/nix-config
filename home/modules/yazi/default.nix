{
    lib,
    pkgs,
    ...
}:
{
    programs.yazi = {
        enable = true;
        shellWrapperName = "y";
        extraPackages = [
            pkgs.lsd
            pkgs.wl-clipboard
        ];
        initLua = ./init.lua;
        settings.plugin.prepend_previewers = [
            {
                url = "*/";
                run = "lsd-preview";
            }
        ];
        plugins = {
            smart-enter = pkgs.yaziPlugins.smart-enter;
            lsd-preview = pkgs.writeTextDir "main.lua" (builtins.readFile ./lsd-preview.lua);
            icon-pad = {
                package = pkgs.writeTextDir "main.lua" (builtins.readFile ./icon-pad.lua);
                setup = true;
            };
        };
        keymap.mgr.prepend_keymap = [
            {
                on = "<Enter>";
                run = "plugin smart-enter";
                desc = "Enter directory or open file";
            }
        ];
    };

    # TokyoNight Night theme, adapted from folke/tokyonight.nvim for yazi 26.x.
    programs.yazi.theme = builtins.fromTOML (builtins.readFile ./theme.toml);

    programs.zsh.shellAliases.fs = "y";

    programs.zsh.initContent = lib.mkOrder 1000 (builtins.readFile ./widget.zsh);
}
