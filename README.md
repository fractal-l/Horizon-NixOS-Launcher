# Horizon Minecraft Rust — NixOS launcher

This flake launches [Horizon](https://playhorizon.dev/), the unofficial Rust
reimplementation of Minecraft: Java Edition 26.3, on x86_64 NixOS. It provides
the libraries and compatibility environment Horizon needs without modifying your
NixOS configuration. Your Minecraft worlds remain in Horizon's own game folder.

## Quick start

Extract the ZIP into your desired directory (including a directory containing
spaces), open a terminal there, and run:

```bash
nix develop
nix run
```

`nix develop` prepares the required NixOS runtime and prints available commands.
`nix run` downloads the Horizon launcher on the first run and starts it. It uses
an isolated Steam-compatible filesystem to handle prebuilt Linux binaries on
NixOS. That runtime now also contains the PulseAudio/ALSA and PipeWire/ALSA
bridges that a prebuilt Horizon client needs to reach KDE's audio server.

To install a menu shortcut under **KDE Applications → Games** (and download the
launcher without opening it), run this in the extracted project directory:

```bash
bash ./install.sh
```

You can now launch **Horizon (Minecraft Rust)** from the application menu, even
when no terminal or development shell is open. No `sudo` needed.

## Git repository

Commit the flake files, including flake.lock, along with the installer, scripts,
assets, tests, README, and .gitignore. The downloaded launcher and Minecraft
files are stored outside this repository, so a fresh clone can set itself up.

## Updates

```bash
nix run .#update        # Download and select the newest official launcher
nix run                 # Launch
```

The official Horizon Launcher also handles its own game Nightly updates.
`nix run .#update` specifically updates the *launcher*. The updater queries
GitHub's official launcher tags (`launcher@x.y.z`), downloads the matching
Linux `.tar.gz` and `SHA256SUMS`, verifies its SHA-256 hash, and switches to
the new installation only after download and extraction succeed.

The launcher files are under:

```text
~/.local/share/horizon-nixos/          # Our downloaded launchers
~/.local/share/horizon-launcher/       # Official launcher's installations/settings
~/.local/share/horizon/                # Horizon game data and worlds
```

`XDG_DATA_HOME` overrides the `~/.local/share` base. Updates never intentionally
delete previous launcher versions, your worlds, or your launcher settings.

## What you need

- NixOS on x86-64 with a Vulkan-capable GPU and working driver (RTX 4090 works).
- Internet access for the initial download and Horizon's own game files.
- A Microsoft account that owns Minecraft: Java Edition.

The first time, follow the Horizon Launcher login/preparation wizard. It can
use an existing Minecraft 26.3 installation from Prism or other launchers, or
download files from Mojang after you sign in.

**Caveats:** Horizon is experimental and does not run Forge, Fabric, or NeoForge
Java mods. The project is unofficial and is not affiliated with Mojang.

## Troubleshooting

- **Audio output:** Horizon's ALSA backend is routed through KDE's default
  PipeWire/PulseAudio output, including USB headsets. Select **System Default**
  in the game's sound settings. The compatibility libraries and ALSA routing
  are confined to this launcher; no NixOS system configuration is changed.
- If Nix complains that flakes are disabled, use `nix --extra-experimental-features
  'nix-command flakes' develop` once, or enable flakes in your NixOS config.
- If the GitHub API is temporarily unavailable or rate-limited, retry the explicit
  update later. An already downloaded launcher still starts with `nix run`.
- If you move this project folder, rerun `bash ./install.sh` to refresh the KDE
  shortcut with its new absolute path.
- You can see the downloaded launcher folder with `nix develop -c horizon-nixos location`.

Reference: [official installation guide](https://playhorizon.dev/docs/install).
