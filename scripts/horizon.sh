#!/usr/bin/env bash
# Runtime updater and launcher. All downloaded data stays outside the Nix store.
set -euo pipefail

readonly ASSET_NAME="horizon-launcher-linux-x86_64.tar.gz"
readonly REPOSITORY="gerdaroot/Horizon-Offline-Launcher"
readonly GITHUB_API="https://api.github.com/repos/${REPOSITORY}"
readonly GITHUB_RELEASES="https://github.com/${REPOSITORY}/releases/download"

if [[ "$(uname -s)" != "Linux" || "$(uname -m)" != "x86_64" ]]; then
  echo "Horizon NixOS launcher only supports x86_64 Linux." >&2
  exit 1
fi

if [[ -n "${XDG_DATA_HOME:-}" ]]; then
  data_dir="${XDG_DATA_HOME}/horizon-nixos"
else
  data_dir="${HOME}/.local/share/horizon-nixos"
fi

say() { printf '[Horizon] %s\n' "$*"; }
fail() { printf '[Horizon] ERROR: %s\n' "$*" >&2; exit 1; }

latest_launcher_tag() {
  local response
  response="$(curl --fail --location --silent --show-error --retry 3 \
    --connect-timeout 15 \
    -H 'Accept: application/vnd.github+json' \
    -H 'User-Agent: horizon-nixos-launcher' \
    "${GITHUB_API}/git/matching-refs/tags/launcher%40")" || return 1

  jq -r '
    .[]? | .ref? // empty
    | select(startswith("refs/tags/launcher@"))
    | sub("^refs/tags/"; "")
    | select(test("^launcher@[0-9]+\\.[0-9]+\\.[0-9]+$"))
  ' <<< "$response" | sort -V | tail -n 1
}

install_latest() {
  local tag version url tmp_dir expected actual target_dir launcher_bin
  say "Checking the latest official launcher release..."
  tag="$(latest_launcher_tag)" || fail "Could not query GitHub launcher tags (network or API rate limit)."
  [[ "$tag" =~ ^launcher@([0-9]+\.[0-9]+\.[0-9]+)$ ]] || fail "No launcher release tag was found."
  version="${BASH_REMATCH[1]}"

  mkdir -p -- "$data_dir/versions"
  target_dir="$data_dir/versions/$tag"

  if [[ ! -f "$target_dir/horizon-nixos-installed" ]]; then
    url="${GITHUB_RELEASES}/launcher%40${version}"
    tmp_dir="$(mktemp -d "$data_dir/.download.XXXXXXXX")"
    # Only our temporary download directory is removed on an interrupted update.
    trap 'rm -rf -- "$tmp_dir"' EXIT

    say "Downloading Horizon Launcher ${version}..."
    curl --fail --location --silent --show-error --retry 3 \
      --connect-timeout 15 --max-time 300 \
      --output "$tmp_dir/$ASSET_NAME" "$url/$ASSET_NAME" \
      || fail "Launcher archive download failed."
    curl --fail --location --silent --show-error --retry 3 \
      --connect-timeout 15 --max-time 60 \
      --output "$tmp_dir/SHA256SUMS" "$url/SHA256SUMS" \
      || fail "Release checksums could not be downloaded."

    expected="$(awk -v asset="$ASSET_NAME" '{name=$2; sub(/^\*/, "", name); if (name == asset) { print $1; exit }}' "$tmp_dir/SHA256SUMS")"
    [[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] || fail "Checksum missing or invalid in official SHA256SUMS."
    actual="$(sha256sum "$tmp_dir/$ASSET_NAME")"
    [[ "${actual%% *}" == "$expected" ]] || fail "SHA-256 mismatch. Keeping your previous launcher."

    mkdir -p -- "$tmp_dir/extracted"
    tar -xzf "$tmp_dir/$ASSET_NAME" -C "$tmp_dir/extracted"
    launcher_bin="$(find "$tmp_dir/extracted" -type f -name horizon-launcher -print -quit)"
    [[ -n "$launcher_bin" ]] || fail "The release did not contain horizon-launcher."
    chmod +x -- "$launcher_bin"

    # Mark complete only after extraction and checksum verification succeed.
    touch -- "$tmp_dir/extracted/horizon-nixos-installed"
    if [[ -e "$target_dir" ]]; then
      fail "Existing incomplete version at $target_dir. Please inspect it first."
    fi
    mv -- "$tmp_dir/extracted" "$target_dir"
    rm -rf -- "$tmp_dir"
    trap - EXIT
  else
    say "Launcher ${version} is already downloaded."
  fi

  # A symlink switch is atomic: a failed update leaves the old version selected.
  local next_link="$data_dir/.current.next.$$"
  ln -s -- "versions/$tag" "$next_link"
  mv -Tf -- "$next_link" "$data_dir/current"
  say "Selected Horizon Launcher ${version}."
}

launch() {
  local binary
  if [[ ! -d "$data_dir/current" ]]; then
    install_latest
  fi
  binary="$(find -L "$data_dir/current" -type f -name horizon-launcher -print -quit)"
  [[ -n "$binary" ]] || fail "Launcher binary is missing; run 'nix run .#update'."
  say "Starting Horizon Launcher through the NixOS compatibility runtime..."
  exec "${HORIZON_STEAM_RUN:-steam-run}" "$binary" "$@"
}

case "${1:-launch}" in
  launch)
    shift || true
    launch "$@"
    ;;
  update)
    shift
    [[ "$#" -eq 0 ]] || fail "'update' does not accept arguments."
    install_latest
    ;;
  location)
    printf '%s\n' "$data_dir"
    ;;
  --help|-h|help)
    printf '%s\n' \
      'Usage: horizon-nixos [launch [arguments] | update | location]' \
      '  launch     Start Horizon, downloading the launcher if needed' \
      '  update     Download and select the latest launcher release' \
      '  location   Print the install/cache directory'
    ;;
  *)
    fail "Unknown command '$1'. Use --help."
    ;;
esac
