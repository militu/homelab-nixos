# TrueNAS owns the files. Only the local, disposable index is writable.
{ pkgs, ... }:
let
  films = "/mnt/truenas/films";
in
{
  fileSystems."${films}" = {
    device = "172.16.16.216:/mnt/mainpool/films";
    fsType = "nfs";
    options = [
      "ro" "hard" "nfsvers=4" "_netdev" "nosuid" "nodev" "noexec"
      "nofail" "x-systemd.automount" "x-systemd.mount-timeout=30s"
    ];
  };

  services.minidlna = {
    enable = true;
    # SMB writes on TrueNAS generate no local inotify events over NFS.
    # On service start, update the existing index (-r) without erasing it.
    package = pkgs.writeShellScriptBin "minidlnad" ''
      exec ${pkgs.minidlna}/bin/minidlnad -r "$@"
    '';
    settings = {
      friendly_name = "Films";
      network_interface = "ens18";
      media_dir = [ "V,${films}" ];
      inotify = "no";
      notify_interval = 60;
    };
  };

  systemd.services.minidlna = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig.RequiresMountsFor = films;
    serviceConfig = {
      ExecStartPre = "${pkgs.coreutils}/bin/test -r ${films}";
      Restart = "on-failure";
      RestartSec = "30s";
      IPAddressDeny = "any";
      IPAddressAllow = [ "localhost" "172.16.16.0/24" "239.255.255.250/32" ];
    };
  };
}
