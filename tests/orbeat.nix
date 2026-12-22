{ inputs, pkgs }:

let
  python = pkgs.python3.withPackages (p: [ p.websockets ]);
  probe = "PYTHONPATH=${inputs.orbeat}/server ${python}/bin/python3 ${./library_probe.py}";
in
pkgs.testers.runNixOSTest {
  name = "orbeat-library";
  node.specialArgs = { inherit inputs; };
  nodes.machine =
    { lib, ... }:
    {
      imports = [ ../apps/orbeat.nix ];
      services.nginx = {
        enable = true;
        virtualHosts."orbeat.nasirk.ca" = {
          enableACME = lib.mkForce false;
          forceSSL = lib.mkForce false;
        };
      };
    };

  testScript = ''
    machine.wait_for_unit("nginx.service")
    machine.wait_for_open_port(8787)
    machine.succeed("${probe} publish")
    machine.succeed("test $(stat -Lc %a /var/lib/orbeat) = 700")
    machine.succeed("systemctl restart orbeat.service")
    machine.wait_for_open_port(8787)
    machine.succeed("${probe} download")
  '';
}
