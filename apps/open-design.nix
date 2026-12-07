{ config, pkgs, inputs, ... }:

# Open Design (github:nexu-io/open-design, packaged in pkgs/open-design): the daemon serves the web UI and /api on
# localhost; nginx terminates TLS and puts HTTP basic auth in front of everything, because the
# daemon runs Claude Code agents that execute commands on this box.
#
# Secrets are not in this repo. The deploy workflow writes them over ssh before deploy-rs:
#   /var/lib/secrets/open-design.env       CLAUDE_CODE_OAUTH_TOKEN=... (repo secret, `claude setup-token`)
#   /var/lib/secrets/open-design.htpasswd  user:hash                  (repo secret OPEN_DESIGN_HTPASSWD)
let
  domain = "design.nasirk.ca";
  port = 7456; # localhost only; not in the firewall
in
{
  imports = [ ../pkgs/open-design/module.nix ];

  services.open-design = {
    enable = true;
    package = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.open-design;
    agentPackages = [ inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.claude-code ];
    inherit port;
    publicOrigin = "https://${domain}";
    environmentFile = "/var/lib/secrets/open-design.env";
    # Local coding agents reach the stdio MCP server over ssh:
    #   ssh -i ~/.ssh/od-mcp od-mcp@mc.nasirk.ca
    # The key can only run `open-design mcp`; nothing else.
    mcp.authorizedKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPklMJLrDfjoJAzcMRxnpccbRAPT9cID+w0Qyjx28PWt nasir@laptop od-mcp"
    ];
  };

  # Re-read the token when the workflow rewrites it.
  systemd.paths.open-design-secrets = {
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathChanged = "/var/lib/secrets/open-design.env";
  };
  systemd.services.open-design-secrets = {
    serviceConfig.Type = "oneshot";
    script = "${pkgs.systemd}/bin/systemctl try-restart open-design.service";
  };

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    basicAuthFile = "/var/lib/secrets/open-design.htpasswd";

    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
      recommendedProxySettings = true;
      extraConfig = ''
        # Chat runs stream over SSE; don't buffer them and don't cut long turns off.
        proxy_buffering off;
        proxy_cache off;
        proxy_read_timeout 1h;
        proxy_send_timeout 1h;
        client_max_body_size 128m;
      '';
    };
  };
}
