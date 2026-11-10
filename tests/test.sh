#!/usr/bin/env bash
# Offline integration test: fake GitHub releases and a fake NixOS runtime.
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
test_dir="$(mktemp -d)"
trap 'rm -rf -- "$test_dir"' EXIT
mkdir -p "$test_dir/bin" "$test_dir/assets/payload" "$test_dir/home"

printf '#!/usr/bin/env bash\nprintf "started %%s\\n" "$*"\n' \
  > "$test_dir/assets/payload/horizon-launcher"
chmod +x "$test_dir/assets/payload/horizon-launcher"
tar -czf "$test_dir/assets/horizon-launcher-linux-x86_64.tar.gz" \
  -C "$test_dir/assets/payload" .
(
  cd "$test_dir/assets"
  sha256sum horizon-launcher-linux-x86_64.tar.gz > SHA256SUMS
)
printf '%s\n' \
  '[{"ref":"refs/tags/launcher@0.2.57"},{"ref":"refs/tags/launcher@0.2.58"}]' \
  > "$test_dir/assets/tags.json"

cat > "$test_dir/bin/curl" <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
output=""
url=""
while (($#)); do
  case "$1" in
    --output) output="$2"; shift 2 ;;
    -H|--connect-timeout|--max-time|--retry) shift 2 ;;
    --*) shift ;;
    *) url="$1"; shift ;;
  esac
done
if [[ "$url" == *matching-refs* ]]; then
  cat "$HORIZON_MOCK_ROOT/tags.json"
else
  cp "$HORIZON_MOCK_ROOT/${url##*/}" "$output"
fi
SCRIPT

cat > "$test_dir/bin/steam-run" <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
printf 'steam-run: %s\n' "$1"
shift
exec "$HORIZON_MOCK_ROOT/payload/horizon-launcher" "$@"
SCRIPT

cat > "$test_dir/bin/nix" <<'SCRIPT'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$HORIZON_MOCK_ROOT/nix-calls.log"
SCRIPT

chmod +x "$test_dir/bin/"*
export HORIZON_MOCK_ROOT="$test_dir/assets"
export XDG_DATA_HOME="$test_dir/home/.local/share"
export HOME="$test_dir/home"
export PATH="$test_dir/bin:$PATH"

output="$(bash "$repo_root/scripts/horizon.sh" update)"
[[ "$output" == *'Selected Horizon Launcher 0.2.58'* ]]
[[ -f "$XDG_DATA_HOME/horizon-nixos/versions/launcher@0.2.58/horizon-nixos-installed" ]]
[[ "$(readlink "$XDG_DATA_HOME/horizon-nixos/current")" == 'versions/launcher@0.2.58' ]]

output="$(bash "$repo_root/scripts/horizon.sh" launch --example)"
[[ "$output" == *'started --example'* ]]
output="$(bash "$repo_root/scripts/horizon.sh" update)"
[[ "$output" == *'already downloaded'* ]]

# Simulate a newer bad release. The selected, working version must survive.
printf '%s\n' '[{"ref":"refs/tags/launcher@0.2.59"}]' \
  > "$test_dir/assets/tags.json"
printf '0000000000000000000000000000000000000000000000000000000000000000  horizon-launcher-linux-x86_64.tar.gz\n' \
  > "$test_dir/assets/SHA256SUMS"
if bash "$repo_root/scripts/horizon.sh" update >/dev/null 2>&1; then
  echo 'Expected bad checksum to reject the update' >&2
  exit 1
fi
[[ "$(readlink "$XDG_DATA_HOME/horizon-nixos/current")" == 'versions/launcher@0.2.58' ]]

# Test the menu entry without calling a real Nix installation.
bash "$repo_root/install.sh" >/dev/null
desktop_file="$XDG_DATA_HOME/applications/org.horizon.NixOS.desktop"
[[ -f "$desktop_file" ]]
grep -q 'Categories=Game;AdventureGame;' "$desktop_file"
grep -q 'Horizon (Minecraft Rust)' "$desktop_file"
grep -q 'run .*#update' "$HORIZON_MOCK_ROOT/nix-calls.log"

echo 'PASS: latest release, launch, idempotent update, checksum rollback, KDE shortcut'
