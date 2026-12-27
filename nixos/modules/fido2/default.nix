{ pkgs, ... }:
{
    environment.systemPackages = [ pkgs.libfido2 ];
    # libfido2 ships rules under etc/, which services.udev.packages ignores.
    environment.etc."udev/rules.d/70-u2f.rules".source =
        "${pkgs.libfido2}/etc/udev/rules.d/70-u2f.rules";
}
