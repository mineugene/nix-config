{ pkgs, ... }:
{
    hardware.i2c.enable = true;

    # Required for OpenRGB to reach SMBus RGB controllers. Drop this if sensor
    # readings misbehave; USB RGB still works without it.
    boot.kernelParams = [ "acpi_enforce_resources=lax" ];

    environment.systemPackages = [ pkgs.openrgb ];
    services.udev.packages = [ pkgs.openrgb ];

    systemd.services.openrgb-off = {
        description = "Blank all detected RGB lighting (headless)";
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-udev-settle.service" ];
        wants = [ "systemd-udev-settle.service" ];
        serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = [
                "-${pkgs.openrgb}/bin/openrgb --noautoconnect --mode direct --color 000000"
                "-${pkgs.openrgb}/bin/openrgb --noautoconnect --mode static --color 000000"
            ];
        };
    };
}
