{ pkgs, ... }:
{
    environment.systemPackages = [ pkgs.libfido2 ];
    # libfido2 ships rules under etc/, which services.udev.packages ignores.
    services.udev.extraRules = builtins.readFile "${pkgs.libfido2}/etc/udev/rules.d/70-u2f.rules";
}
