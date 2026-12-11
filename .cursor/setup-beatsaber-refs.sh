#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MANIFEST="${ROOT}/NullponSpectrum/manifest.json"
REFS="${ROOT}/Refs"
GAME_VER="$(jq -r '.gameVersion' "$MANIFEST")"

if [[ -z "$GAME_VER" || "$GAME_VER" == "null" ]]; then
  echo "Could not read gameVersion from $MANIFEST" >&2
  exit 1
fi

ARCHIVE_URL="https://github.com/beat-forge/beatsaber-stripped/archive/refs/heads/version/${GAME_VER}.tar.gz"
echo "Fetching stripped Beat Saber references for ${GAME_VER}..."
rm -rf "$REFS"
mkdir -p "$REFS"
curl -fsSL "$ARCHIVE_URL" -o /tmp/beatsaber-stripped.tar.gz
tar -xzf /tmp/beatsaber-stripped.tar.gz -C "$REFS" --strip-components=1

PLUGIN_DIR="${REFS}/Plugins"
mkdir -p "$PLUGIN_DIR"

fetch_release_dll() {
  local repo="$1" tag="$2" dll="$3"
  if [[ -f "${PLUGIN_DIR}/${dll}.dll" ]]; then
    echo "${dll}.dll already present"
    return
  fi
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

echo "Refs ready under ${REFS} (game ${GAME_VER}, BSML ${BSML_VER}, SiraUtil ${SIRA_VER})"