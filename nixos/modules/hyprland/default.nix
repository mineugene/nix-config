# Hyprland session for hosts whose GPU driver comes from the kernel, such as
# an AMD APU. Hosts that need a vendor driver module import this and add it.
{ config, lib, ... }:
let
    cfg = config.mine.sessionLock.yubikey;
in
{
    options.mine.sessionLock.yubikey = {
        enable = lib.mkEnableOption "YubiKey FIDO2 unlock for the Quickshell session lock";

        authFile = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = ''
                pam_u2f mapping file holding the enrolled credentials. The lock
                reads it as the logged-in user, so it must stay readable by that
                user.
            '';
        };

        origin = lib.mkOption {
            type = lib.types.str;
            default = "pam://session-lock";
            description = ''
                pam_u2f relying party. Hosts that share this value share
                credentials, so enroll with the same value.
            '';
        };
    };

    config = lib.mkMerge [
        {
            programs.hyprland = {
                enable = true;
                withUWSM = true;
                xwayland.enable = false;
            };

            xdg.portal.config.hyprland.default = [
                "hyprland"
                "gtk"
            ];

            services.xserver.enable = false;

            security = {
                pam.services.shell-lock = { };
                rtkit.enable = true;
            };
        }
        (lib.mkIf cfg.enable {
            assertions = [
                {
                    assertion = cfg.authFile != null;
                    message = "mine.sessionLock.yubikey.authFile must name the pam_u2f mapping file.";
                }
            ];

            # Scope u2f to this PAM service; the global option would add it
            # to every service.
            security.pam.u2f.settings = {
                authfile = cfg.authFile;
                cue = true;
                origin = cfg.origin;
                pinverification = 1;
                userverification = 0;
            };

            security.pam.services.shell-lock-fido2 = {
                unixAuth = false;
                u2f.enable = true;
                u2f.control = "sufficient";
            };
        })
    ];
}
