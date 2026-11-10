#!/usr/bin/env bash
# User-local KDE / XDG application-menu integration (no sudo required).
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
applications_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
icons_dir="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps"
bin_dir="$HOME/.local/bin"
desktop_file="$applications_dir/org.horizon.NixOS.desktop"
wrapper="$bin_dir/horizon-nixos-desktop"
nix_bin="$(command -v nix || true)"

if [[ -x /run/current-system/sw/bin/nix ]]; then
  nix_bin=/run/current-system/sw/bin/nix
fi
[[ -n "$nix_bin" ]] || { echo 'Nix is not installed or not in PATH.' >&2; exit 1; }

printf '[Horizon] Downloading or updating the launcher first...\n'
"$nix_bin" --extra-experimental-features 'nix-command flakes' \
  run "${project_dir}#update"

mkdir -p -- "$applications_dir" "$icons_dir" "$bin_dir"
install -m 0644 -- "$project_dir/assets/horizon-nixos.svg" \
  "$icons_dir/horizon-nixos.svg"

# Quote the Nix executable and project path as Bash arguments; spaces are safe.
{
  printf '%s\n' '#!/usr/bin/env bash'
  printf 'exec %q --extra-experimental-features %q run %q -- "$@"\n' \
    "$nix_bin" 'nix-command flakes' "$project_dir"
} > "$wrapper"
chmod 0755 -- "$wrapper"

# The desktop entry calls a path with no whitespace-sensitive arguments.
{
  printf '%s\n' '[Desktop Entry]'
  printf '%s\n' 'Type=Application'
  printf '%s\n' 'Version=1.0'
  printf '%s\n' 'Name=Horizon (Minecraft Rust)'
  printf '%s\n' 'Comment=Launch Minecraft Java Edition rewritten in Rust'
  printf 'Exec=%s\n' "$wrapper"
  printf '%s\n' 'Icon=horizon-nixos'
  printf '%s\n' 'Terminal=false'
  printf '%s\n' 'Categories=Game;AdventureGame;'
  printf '%s\n' 'StartupNotify=true'
} > "$desktop_file"
chmod 0644 -- "$desktop_file"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$applications_dir" || true
fi
if command -v kbuildsycoca6 >/dev/null 2>&1; then
  kbuildsycoca6 >/dev/null 2>&1 || true
fi

printf '\n[Horizon] Installed successfully!\n'
printf '  KDE application menu: Games -> Horizon (Minecraft Rust)\n'
printf '  Desktop entry: %s\n' "$desktop_file"
printf '  Update later: cd %q && nix run .#update\n' "$project_dir"
