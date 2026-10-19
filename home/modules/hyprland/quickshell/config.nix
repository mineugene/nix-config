{
    config,
    lib,
    pkgs,
    osConfig ? { },
}:
let
    theme = config.mine.desktop.theme;
    # One column is one interface font size. Menus and the month grid stay narrow;
    # dashboards need room for their rows.
    narrowColumns = 20;
    calendarColumns = 24;
    panelColumns = 30;
    # The keybinding list holds two columns of key and label pairs, each with
    # the room of a panel.
    keybindingColumns = 2 * panelColumns;
    narrowNames = [
        "menu"
        "profile"
    ];
    calendarNames = [ "calendar" ];
    keybindingNames = [ "keybindings" ];
    panelNames = [
        "audio"
        "audioDevices"
        "battery"
        "bluetooth"
        "ethernet"
        "hardware"
        "notifications"
        "wifi"
    ];
    trueBlack =
        theme.bar.trueBlack || lib.any (monitor: monitor.cm == "hdr") config.mine.desktop.display.monitors;
    tokens = {
        defaultMode = theme.defaultMode;
        colors = lib.recursiveUpdate theme.colors {
            dark.barBackground = if trueBlack then "#000000" else theme.colors.dark.background;
            light.barBackground = theme.colors.light.background;
        };
        fonts = {
            interface = {
                inherit (theme.fonts.interface) family size;
            };
            monospace.family = theme.fonts.monospace.family;
        };
        radius = theme.radius;
        cornerRoundingPower = theme.cornerRoundingPower;
        borderWidth = theme.border.width;
        spacing = theme.spacing;
        barHeight = theme.bar.height;
        popupPadding = theme.popup.padding;
        animation = theme.animation;
        popupWidth =
            lib.genAttrs (narrowNames ++ calendarNames) (_: narrowColumns * theme.fonts.interface.size)
            // lib.genAttrs calendarNames (_: calendarColumns * theme.fonts.interface.size)
            // lib.genAttrs keybindingNames (_: keybindingColumns * theme.fonts.interface.size)
            // lib.genAttrs panelNames (_: panelColumns * theme.fonts.interface.size);
        username = config.home.username;
        audioExtension = config.mine.desktop.audio.extension != null;
        # The runtime probe hides this reading when the daemon stops answering.
        powerProfiles = osConfig.services.power-profiles-daemon.enable or false;
    };
    extension = config.mine.desktop.audio.extension;
    link = directory: name: {
        inherit name;
        path = directory + "/${name}";
    };
in
{
    qml =
        if extension == null then
            builtins.path {
                path = ./qml;
                name = "quickshell-desktop";
            }
        else
            pkgs.linkFarm "quickshell-desktop" (
                map (link ./qml) (builtins.attrNames (builtins.readDir ./qml))
                ++ map (link extension.qml) (builtins.attrNames (builtins.readDir extension.qml))
            );
    tokens = pkgs.writeText "quickshell-tokens.json" (builtins.toJSON tokens);
}
