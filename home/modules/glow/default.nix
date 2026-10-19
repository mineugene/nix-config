{ pkgs, ... }:
{
    home.packages = [ pkgs.glow ];

    xdg.configFile."glow/glow.yml".source = (pkgs.formats.yaml { }).generate "glow.yml" {
        style = "auto";
        mouse = false;
        # Glow suppresses graphics sequences when an external pager is enabled.
        pager = false;
        width = 0;
        all = false;
        images = true;
        imageMaxRows = 20;
        loadRemoteImages = false;
    };
}
