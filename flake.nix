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

      # Include the ALSA -> PipeWire/PulseAudio bridge in Horizon's FHS runtime.
      horizonSteamRun = (pkgs.steam.override {
        extraLibraries = ps: with ps; [
          alsa-lib
          alsa-plugins
          libpulseaudio
          pipewire
        ];
      }).run-free;

      # Horizon's ALSA backend can open hw: directly; redirect playback to
      # the KDE default sink through pipewire-pulse. This is launcher-local.
      horizonPulseConfig = pkgs.writeText "horizon-alsa-pulse.conf" ''
        <${pkgs.alsa-lib}/share/alsa/alsa.conf>

        pcm_type.!pulse {
          libs.native = ${pkgs.alsa-plugins}/lib/alsa-lib/libasound_module_pcm_pulse.so
        }
        ctl_type.!pulse {
          libs.native = ${pkgs.alsa-plugins}/lib/alsa-lib/libasound_module_ctl_pulse.so
        }

        pcm.!default {
          type pulse
          hint {
            show on
            description "PipeWire/PulseAudio (KDE default output)"
          }
        }
        ctl.!default { type pulse }

        pcm.!hw {
          @args [ CARD DEV SUBDEV ]
          @args.CARD { type string default "0" }
          @args.DEV { type integer default 0 }
          @args.SUBDEV { type integer default -1 }
          type pulse
        }

        pcm.!plughw {
          @args [ CARD DEV SUBDEV ]
          @args.CARD { type string default "0" }
          @args.DEV { type integer default 0 }
          @args.SUBDEV { type integer default -1 }
          type pulse
        }

        pcm.!sysdefault {
          @args [ CARD ]
          @args.CARD { type string default "0" }
          type pulse
        }
      '';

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
          horizonSteamRun
          xdg-utils
        ];
        text = ''
          export ALSA_CONFIG_PATH="${horizonPulseConfig}"
          export HORIZON_STEAM_RUN="${horizonSteamRun}/bin/steam-run"
        '' + builtins.readFile ./scripts/horizon.sh;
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
