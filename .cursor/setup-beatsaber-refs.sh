#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=refs-lib.sh
source "${ROOT}/.cursor/refs-lib.sh"
cd "$ROOT"

MANIFEST="${ROOT}/NullponSpectrum/manifest.json"
REFS="$(refs_root "$ROOT")"
GAME_VER="$(jq -r '.gameVersion' "$MANIFEST")"

if [[ -z "$GAME_VER" || "$GAME_VER" == "null" ]]; then
  echo "Could not read gameVersion from $MANIFEST" >&2
  exit 1
fi

if refs_are_complete "$ROOT" "$MANIFEST"; then
  echo "Refs already up to date under ${REFS}"
  exit 0
fi

STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT

ARCHIVE_URL="https://github.com/beat-forge/beatsaber-stripped/archive/refs/heads/version/${GAME_VER}.tar.gz"
echo "Fetching stripped Beat Saber references for ${GAME_VER}..."
mkdir -p "$STAGING"
curl -fsSL "$ARCHIVE_URL" -o /tmp/beatsaber-stripped.tar.gz
tar -xzf /tmp/beatsaber-stripped.tar.gz -C "$STAGING" --strip-components=1

PLUGIN_DIR="${STAGING}/Plugins"
mkdir -p "$PLUGIN_DIR"

fetch_release_dll() {
  local repo="$1" tag="$2" dll="$3"
  local tmp
  tmp="$(mktemp -d)"
  echo "Downloading ${dll} from ${repo} ${tag}..."
  gh release download "$tag" -R "$repo" -D "$tmp"
  for z in "$tmp"/*.zip; do
    [[ -f "$z" ]] || continue
    unzip -qo "$z" -d "${tmp}/extract"
  done
  local found
  found="$(find "$tmp" -name "${dll}.dll" | head -1)"
  if [[ -z "$found" ]]; then
    echo "Could not find ${dll}.dll in ${repo} release ${tag}" >&2
    exit 1
  fi
  cp "$found" "${PLUGIN_DIR}/${dll}.dll"
  rm -rf "$tmp"
}

BSML_VER="$(jq -r '.dependsOn.BeatSaberMarkupLanguage | ltrimstr("^")' "$MANIFEST")"
SIRA_VER="$(jq -r '.dependsOn.SiraUtil | ltrimstr("^")' "$MANIFEST")"

fetch_release_dll "monkeymanboy/BeatSaberMarkupLanguage" "v${BSML_VER}" "BSML"
fetch_release_dll "Auros/SiraUtil" "v${SIRA_VER}" "SiraUtil"

refs_expected_stamp "$MANIFEST" > "${STAGING}/.cursor-refs-stamp.json"

rm -rf "$REFS"
mv "$STAGING" "$REFS"
trap - EXIT

echo "Refs ready under ${REFS} (game ${GAME_VER}, BSML ${BSML_VER}, SiraUtil ${SIRA_VER})"