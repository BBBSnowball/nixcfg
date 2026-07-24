{ lib, pkgs, ... }:
let
  name = "ffmpeg-sandbox";
  socket = "/run/${name}.sock";

  wrap = pkgs: pkg: let
    inherit (pkgs) lib;
  in pkgs.runCommand "ffmpeg-sandboxed-${pkg.version}" {} ''
    mkdir -p $out/bin
    substitute ${./client.py} $out/bin/.${name}-client \
      --replace-fail "#!/usr/bin/env python3" "#!${pkgs.python3}/bin/python3"
    chmod +x $out/bin/.${name}-client
    for x in ffmpeg ffprobe ; do
      ln -s ${lib.getExe' pkg ""}$x $out/bin/$x-unwrapped
      ln -s .${name}-client $out/bin/$x
    done
  '';
in
{
  nixpkgs.overlays = [ (final: prev: rec {
    ffmpeg-headless-wrap = wrap final prev.ffmpeg-headless;
    ffmpeg-headless-real = prev.ffmpeg-headless;
    #ffmpeg-headless = ffmpeg-headless-wrap;
  }) ];

  environment.etc.debug-ffmpeg.source = pkgs.ffmpeg-headless-wrap;

  users.groups.ffmpeg-client = { };
  users.users.mastodon.extraGroups = [ "ffmpeg-client" ];

  systemd.sockets.${name} = {
    description = "run ffmpeg in sandbox";
    wantedBy = [ "sockets.target" ];
    listenStreams = [ socket ];
    socketConfig = {
      Accept = true;  # inetd mode

      SocketUser = "root";
      SocketGroup = "ffmpeg-client";
      SocketMode = "0660";
    };
  };

  systemd.services."${name}@" = {
    description = "ffmpeg in sandbox (inetd)";

    path = with pkgs; [
      util-linux
      ffmpeg-headless-real
      bubblewrap
      python3
    ];

    # run under bubblewrap
    # -> actually, we don't. systemd protections are more useful in our case.
    #environment.USE_BWRAP = "1";

    serviceConfig = {
      #NOTE ${./server.py} not ./server.py because we don't want to refer to the full flake.
      #     This would restart the the container whenever anything in the flake is changed.
      ExecStart = "${./server.py}";

      StandardInput = "socket";
      StandardError = "journal";

      DynamicUser = true;

      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      #PrivateNetwork = true;  # not supported here, disabled to avoid warning
      #RestrictAddressFamilies = "none";
      RestrictAddressFamilies = "AF_UNIX";  # used for logging
      PrivateIPC = true;
      PrivatePIDs = true;
      PrivateUsers = true;
      ProtectKernelLogs = true;
      SystemCallFilter = "@system-service";
      SystemCallArchitectures = "native";
      RestrictNamespaces = true;
      LockPersonality = true;
    };
  };
}
