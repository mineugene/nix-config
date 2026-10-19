{ lib, config, ... }:
{
    networking = {
        networkmanager.enable = lib.mkDefault false;
        useNetworkd = true;
        useDHCP = true;
        wireless.iwd.enable = true;
    };

    # resolved cannot run beside a host-provided resolv.conf.
    services.resolved.enable = !config.networking.useHostResolvConf;

    # The bar's privileged iwd actions use pkexec. Hosts may disable this to
    # keep iwd unprivileged; its D-Bus policy already authorizes wheel.
    security.polkit.enablePkexecWrapper = lib.mkDefault true;
}
