{ lib, pkgs, ... }:
{
    users.groups.plugdev = { };

    services.pcscd.enable = true;
    services.udev.packages = [ pkgs.yubikey-personalization ];
    hardware.gpgSmartcards.enable = true;

    environment.systemPackages = [
        pkgs.pcsclite.lib
        pkgs.yubikey-manager
    ];

    programs.yubikey-touch-detector = {
        enable = true;
        # The Home Manager module owns the notification UI.
        libnotify = false;
        verbose = true;
    };
    systemd.user.services.yubikey-touch-detector = {
        description = "Watch for pending YubiKey touch and expose events via unix socket";
        environment.GNUPGHOME = "%h/.local/share/gnupg";
        # Start without a graphical session, including WSL.
        wantedBy = lib.mkForce [ "default.target" ];
        partOf = lib.mkForce [ ];
    };
}
