{ pkgs, inputs, ... }:

let
  game = inputs.orbeat.packages.${pkgs.stdenv.hostPlatform.system};
  domain = "orbeat.nasirk.ca";
  port = "8787";
  raceSocket = {
    proxyPass = "http://127.0.0.1:${port}";
    proxyWebsockets = true;
    recommendedProxySettings = true;
    extraConfig = ''
      proxy_read_timeout 90s;
      proxy_send_timeout 90s;
      proxy_buffering off;
    '';
  };
in
{
  systemd.services.orbeat = {
    description = "Orbeat race lobbies";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    serviceConfig = {
      ExecStart = "${game.race-server}/bin/orbeat-server --host 127.0.0.1 --port ${port} --origin https://${domain}";
      Restart = "on-failure";
      RestartSec = 3;
      DynamicUser = true;
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      RestrictSUIDSGID = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_UNIX"
      ];
      MemoryMax = "512M";
      LimitNOFILE = 1024;
    };
  };

  services.nginx.additionalModules = [ pkgs.nginxModules.brotli ];
  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    root = "${game.web}";
    locations."= /race" = raceSocket;
    locations."= /race/file" = raceSocket;
    locations."/".extraConfig = ''
      brotli_static on;
      gzip_static on;
      add_header Vary Accept-Encoding always;
      add_header Cross-Origin-Opener-Policy same-origin always;
      add_header Cross-Origin-Embedder-Policy require-corp always;
      add_header X-Content-Type-Options nosniff always;
      # Godot uses fixed names; Nix timestamps cannot distinguish equal-size releases.
      etag off;
      if_modified_since off;
      add_header Cache-Control "no-cache" always;
    '';
  };
}
