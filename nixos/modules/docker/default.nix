{ activeUser, pkgs, ... }:
{
    virtualisation.docker.enable = true;
    virtualisation.docker.package = pkgs.docker_29;

    networking.dhcpcd.denyInterfaces = [ "veth*" ];

    users.users.${activeUser}.extraGroups = [ "docker" ];
}
