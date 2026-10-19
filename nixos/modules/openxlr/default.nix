{
    security.rtkit.enable = true;

    services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        wireplumber.enable = true;
    };

    services.openxlr.enable = true;

    services.pipewire.wireplumber.extraConfig."90-openxlr-capture-routing" = {
        "stream.rules" = [
            {
                matches = [ { "media.class" = "Stream/Input/Audio"; } ];
                actions."update-props" = {
                    "node.dont-fallback" = true;
                    "node.linger" = true;
                };
            }
        ];
        "wireplumber.components" = [
            {
                name = "${./lua/restore-capture-target.lua}";
                type = "script/lua";
            }
        ];
    };

    # WirePlumber cannot process SIGTERM while a USB transfer is stuck, which
    # would otherwise cost the full 90 s stop timeout.
    systemd.user.services.wireplumber.serviceConfig.TimeoutStopSec = "20s";
}
