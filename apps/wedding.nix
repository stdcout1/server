{ lib, pkgs, inputs, ... }:

# The wedding invitations (github:stdcout1/wedding, docs/deployment.md there): one static site
# per invitation tier, each on its own hostname, served by nginx straight from the package
# (share/wedding/<id>). Nothing else runs. The wedding repo's workflow bumps the `wedding` input
# in flake.lock on every push to its master, which deploys it.
let
  wedding = inputs.wedding.packages.${pkgs.stdenv.hostPlatform.system}.wedding;

  # Tier id (INVITES in the wedding repo's src/data/events.ts) → hostname. A new tier is one line
  # here. Its DNS record must exist before the deploy: if the ACME certificate can't be issued,
  # the activation fails and deploy-rs rolls back.
  hosts = {
    udsv = "unv5.nasirk.ca"; # Ubtan, Nikkah & Dholki, Shaadi, Valima
    dsv = "ctcs.nasirk.ca"; # Nikkah & Dholki, Shaadi, Valima
    sv = "oo6s.nasirk.ca"; # Shaadi, Valima
    s = "rxlt.nasirk.ca"; # Shaadi
    ds = "um2t.nasirk.ca"; # Nikkah & Dholki, Shaadi
  };

  # The invitations are only for whoever has the link: no search engines, and no Referer handing
  # the hostname to the maps and WhatsApp links they open. Repeated in every location that adds a
  # header of its own, because an add_header there replaces the server's instead of adding to them.
  headers = ''
    add_header X-Robots-Tag "noindex, nofollow" always;
    add_header Referrer-Policy "no-referrer" always;
    add_header X-Content-Type-Options "nosniff" always;
  '';

  vhost = id: {
    enableACME = true;
    forceSSL = true;
    root = "${wedding}/share/wedding/${id}";

    # Most guests open the link on a phone, over mobile data. Not on by default here. (nginx's
    # mime.types sends .js as text/javascript.)
    extraConfig = ''
      gzip on;
      gzip_vary on;
      gzip_types text/css text/javascript application/javascript image/svg+xml application/json;
      ${headers}
    '';

    # Unknown paths get the invitation.
    locations."/".tryFiles = "$uri $uri/ /index.html";
    locations."= /index.html".extraConfig = ''
      add_header Cache-Control "no-cache";
      ${headers}
    '';
    # Vite puts a content hash in every file name here.
    locations."/assets/".extraConfig = ''
      add_header Cache-Control "public, max-age=31536000, immutable";
      ${headers}
    '';
  };
in
{
  services.nginx.virtualHosts = lib.mapAttrs' (id: host: lib.nameValuePair host (vhost id)) hosts;
}
