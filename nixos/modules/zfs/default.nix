{ pkgs, ... }:
{
    boot.supportedFilesystems = [ "zfs" ];
    boot.zfs = {
        forceImportRoot = false;
        package = pkgs.zfs_unstable;
        # Fallback for encrypted pools normally unlocked through NBDE. Inert
        # when no dataset uses keylocation=prompt.
        requestEncryptionCredentials = true;
    };

    services.zfs = {
        trim.enable = true;
        autoScrub.enable = true;
        autoSnapshot = {
            enable = true;
            frequent = 4;
            hourly = 24;
            daily = 7;
            weekly = 4;
            monthly = 12;
        };
    };

    zramSwap = {
        enable = true;
        algorithm = "zstd";
        memoryPercent = 50;
    };

    boot.kernel.sysctl = {
        # ZRAM prefers compressed RAM over dropping file caches.
        "vm.swappiness" = 180;
        # ZFS manages its own ARC, so reclaim dentries and inodes sooner.
        "vm.vfs_cache_pressure" = 50;
    };
}
