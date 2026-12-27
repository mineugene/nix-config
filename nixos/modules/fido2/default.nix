{ pkgs, ... }:
{
    environment.systemPackages = [ pkgs.libfido2 ];
    services.udev.packages = [ pkgs.libfido2 ];
}
