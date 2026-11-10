{
  description = "Horizon Minecraft Rust launcher for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      launcher = pkgs.writeShellApplication {
        name = "horizon-nixos";
        runtimeInputs = with pkgs; [
          coreutils
          curl
          findutils
          gnugrep
          gnused
          gnutar
          gzip
          jq
          steam-run
          xdg-utils
        ];
        text = builtins.readFile ./scripts/horizon.sh;
      };

      updater = pkgs.writeShellApplication {
        name = "horizon-update";
        runtimeInputs = [ launcher ];
        text = ''exec horizon-nixos update "$@"'';
      };
    in
    {
      packages.${system} = {
        default = launcher;
        update = updater;
      };

      apps.${system} = {
        default = {
          type = "app";
          program = "${launcher}/bin/horizon-nixos";
        };
        update = {
          type = "app";
          program = "${updater}/bin/horizon-update";
        };
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [ launcher updater pkgs.desktop-file-utils ];
        shellHook = ''
          echo ""
          echo "  Horizon (Minecraft Rust) - NixOS"
          echo "  --------------------------------"
          echo "  nix run            Launch Horizon (downloads it on first run)"
          echo "  nix run .#update   Fetch the newest Horizon launcher"
          echo "  ./install.sh       Install launcher + KDE Games menu entry"
          echo "  horizon-nixos      Launch directly from this dev shell"
          echo ""
        '';
      };
    };
}
