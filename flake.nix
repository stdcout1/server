{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.disko.url = "github:nix-community/disko";
  inputs.disko.inputs.nixpkgs.follows = "nixpkgs";
  inputs.nixos-facter-modules.url = "github:numtide/nixos-facter-modules";
  inputs.deploy-rs.url = "github:serokell/deploy-rs";
  inputs.easyshort.url = "github:stdcout1/easyshort";
  inputs.qmovie.url = "github:stdcout1/qmovie";
  inputs.tarkeeb.url = "github:stdcout1/tarkeebtool";
  inputs.orbeat.url = "github:stdcout1/orbeat/main";
  inputs.wedding.url = "github:stdcout1/wedding";
  # Open Design, straight from upstream. Packaged in pkgs/open-design; bumped weekly by
  # .github/workflows/open-design-update.yml, which opens a PR. It builds with its own newer
  # nixpkgs (Node 24, pnpm 10, current claude-code) so the rest of the system is untouched.
  inputs.open-design-src = {
    url = "github:nexu-io/open-design";
    flake = false;
  };
  inputs.nixpkgs-od.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.nix-minecraft.url = "github:Infinidoge/nix-minecraft";


  outputs =
    inputs@{ self
    , nixpkgs
    , disko
    , nixos-facter-modules
    , deploy-rs
    , ...
    }:
    let
      system = "x86_64-linux";
    in
    {
      checks.${system}.orbeat = import ./tests/orbeat.nix {
        inherit inputs;
        pkgs = nixpkgs.legacyPackages.${system};
      };

      packages.${system} =
        let
          pkgsOd = import inputs.nixpkgs-od {
            inherit system;
            config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "claude-code";
          };
        in
        {
          open-design = pkgsOd.callPackage ./pkgs/open-design/package.nix {
            src = inputs.open-design-src;
            # Updated by the open-design-update workflow alongside the input.
            pnpmDepsHash = nixpkgs.lib.fileContents ./pkgs/open-design/pnpm-deps.hash;
          };
          claude-code = pkgsOd.claude-code;
        };

      # Slightly experimental: Like generic, but with nixos-facter (https://github.com/numtide/nixos-facter)
      # nixos-anywhere --flake .#generic-nixos-facter --generate-hardware-config nixos-facter facter.json <hostname>
      nixosConfigurations.generic-nixos-facter = nixpkgs.lib.nixosSystem {
        system = system;
        modules = [
          disko.nixosModules.disko
          ./nginx.nix
          ./configuration.nix
          nixos-facter-modules.nixosModules.facter
          {
            config.facter.reportPath =
              if builtins.pathExists ./facter.json then
                ./facter.json
              else
                throw "Have you forgotten to run nixos-anywhere with `--generate-hardware-config nixos-facter ./facter.json`?";
          }
        ];
        specialArgs = { inherit inputs; };
      };
      deploy.nodes.server = {
        hostname = "mc.nasirk.ca";
        sshUser = "root";
        sshOpts = [ "-i" "~/.ssh/server" ]; # or use ssh-agent
        profiles.server = {
          user = "root";
          magicRollback = false;
          path = deploy-rs.lib.${system}.activate.nixos self.nixosConfigurations.generic-nixos-facter;
        };
      };
    };
}
