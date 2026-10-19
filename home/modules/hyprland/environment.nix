{
    config,
    lib,
    pkgs,
    ...
}:
let
    theme = config.mine.desktop.theme;
in
{
    home.pointerCursor = {
        enable = true;
        package = pkgs.capitaine-cursors;
        name = "capitaine-cursors-white";
        size = 24;
        gtk.enable = true;
    };

    home.packages = [
        pkgs.grim
        pkgs.slurp
        pkgs.wl-clipboard
        theme.fonts.interface.package
        theme.fonts.monospace.package
        theme.fonts.serif.package
        pkgs.iosevka-ss04-nf
        pkgs.nerd-fonts.symbols-only
    ];

    # Subpixel rendering causes colour fringing on non-stripe OLED panels.
    fonts.fontconfig = {
        enable = true;
        antialiasing = lib.mkDefault true;
        hinting = lib.mkDefault "slight";
        subpixelRendering = lib.mkDefault "none";
        defaultFonts.monospace = [ theme.fonts.monospace.family ];
        defaultFonts.sansSerif = [ theme.fonts.interface.family ];
        defaultFonts.serif = [ theme.fonts.serif.family ];
        # Pango reads the slashed zero only from a font-level `zero` feature.
        configFile.ibm-plex-slashed-zero = {
            enable = true;
            priority = 60;
            text = builtins.readFile (
                pkgs.replaceVars ./config/ibm-plex-slashed-zero.conf.in {
                    interfaceFamily = theme.fonts.interface.family;
                }
            );
        };
    };

    home.sessionVariables = {
        BROWSER = "chromium-browser";
        GDK_BACKEND = "wayland";
        NIXOS_OZONE_WL = "1";
        QT_QPA_PLATFORM = "wayland";
        XDG_CURRENT_DESKTOP = "Hyprland";
    };

    gtk = {
        enable = true;
        font.name = "${theme.fonts.interface.family} 11";
        theme = {
            name = "Adwaita";
            package = pkgs.gnome-themes-extra;
        };
        # gnome-themes-extra has no GTK4 theme; keep Home Manager from importing
        # a missing gtk-4.0/gtk.css when downstream aliases gtk4.theme.
        gtk4.theme = lib.mkForce null;
    };

    qt = {
        enable = true;
        platformTheme.name = "gtk3";
    };
}
