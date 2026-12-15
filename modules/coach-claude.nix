# Only the Coach mounts the socket directory. No TCP listener and no OAuth in k3s.
{ config, pkgs, ... }:
{
  systemd.sockets.coach-claude = {
    description = "Private Claude request socket for the Coach";
    wantedBy = [ "sockets.target" ];
    socketConfig = {
      ListenStream = "/run/coach-claude/opus.sock";
      Accept = true;
      DirectoryMode = "0755";
      SocketUser = "amadeus"; # same uid as the non-root Coach pod
      SocketMode = "0600";
      MaxConnections = 1;
      RemoveOnStop = true;
    };
  };

  systemd.services."coach-claude@" = {
    description = "One isolated Coach review via Claude";
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python3 -I -B ${./coach-claude.py} /run/coach-opus";
      StandardInput = "socket";
      StandardOutput = "socket";
      StandardError = "null";
      DynamicUser = true;
      LoadCredential = "oauth:${config.age.secrets.claude-oauth-token.path}";
      BindReadOnlyPaths = [ "/home/amadeus/.local/bin/claude:/run/coach-opus" ];
      ProtectHome = "tmpfs";
      ProtectSystem = "strict";
      PrivateTmp = true;
      PrivateDevices = true;
      NoNewPrivileges = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      ProtectKernelModules = true;
      RestrictSUIDSGID = true;
      UMask = "0077";
      RuntimeMaxSec = 95;
      MemoryMax = "1G";
      TasksMax = 96;
      LimitCORE = 0;
    };
  };
}
