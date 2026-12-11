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

# Stage next to Refs so rename is atomic on the repo filesystem (not /tmp).
REFS_PARENT="$(dirname "$REFS")"
STAGING="${REFS_PARENT}/Refs.staging.$$"
BACKUP="${REFS_PARENT}/Refs.bak.$$"
PROMOTED=false

recover_refs_from_backup() {
  if [[ -d "$REFS" ]]; then
    return
  fi
  local d
  for d in "${REFS_PARENT}"/Refs.bak.*; do
    [[ -e "$d" ]] || continue
    [[ "$d" == "$BACKUP" ]] && continue
    if refs_tree_has_required_files "$d"; then
      echo "Recovering refs from ${d}..."
      mv "$d" "$REFS"
      return
    fi
  done
}

prune_stale_staging_dirs() {
  local keep="${1:-}"
  local d
  for d in "${REFS_PARENT}"/Refs.staging.*; do
    [[ -e "$d" ]] || continue
    [[ -n "$keep" && "$d" == "$keep" ]] && continue
    rm -rf "$d"
  done
}

prune_orphaned_backups() {
  local keep="${1:-}"
  refs_are_complete "$ROOT" "$MANIFEST" || return 0
  local d
  for d in "${REFS_PARENT}"/Refs.bak.*; do
    [[ -e "$d" ]] || continue
    [[ -n "$keep" && "$d" == "$keep" ]] && continue
    rm -rf "$d"
  done
}

prune_when_refs_complete() {
  prune_stale_staging_dirs ""
  prune_orphaned_backups ""
}

cleanup_on_exit() {
  rm -rf "$STAGING"
  if [[ "$PROMOTED" == true ]]; then
    rm -rf "$BACKUP"
    return
  fi
  if [[ -d "$BACKUP" ]]; then
    if ! refs_are_complete "$ROOT" "$MANIFEST"; then
      rm -rf "$REFS"
      mv "$BACKUP" "$REFS"
    else
      rm -rf "$BACKUP"
    fi
  fi
}

on_signal() {
  cleanup_on_exit
  exit 130
}

if refs_are_complete "$ROOT" "$MANIFEST"; then
  prune_when_refs_complete
  echo "Refs already up to date under ${REFS}"
  exit 0
fi

recover_refs_from_backup
if refs_are_complete "$ROOT" "$MANIFEST"; then
  prune_when_refs_complete
  echo "Refs already up to date under ${REFS}"
  exit 0
fi
prune_stale_staging_dirs "$STAGING"
trap cleanup_on_exit EXIT
trap on_signal INT TERM

rm -rf "$STAGING"
mkdir -p "$STAGING"

ARCHIVE_URL="https://github.com/beat-forge/beatsaber-stripped/archive/refs/heads/version/${GAME_VER}.tar.gz"
echo "Fetching stripped Beat Saber references for ${GAME_VER}..."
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

refs_tree_has_required_files "$STAGING" || {
  echo "Staged reference tree is missing required assemblies" >&2
  exit 1
}

# Stamp last: only present when the tree is complete and ready to promote.
refs_expected_stamp "$MANIFEST" > "${STAGING}/$(refs_stamp_basename)"

rm -rf "$BACKUP"
if [[ -d "$REFS" ]]; then
  mv "$REFS" "$BACKUP"
fi
if ! mv "$STAGING" "$REFS"; then
  if [[ -d "$BACKUP" ]]; then
    mv "$BACKUP" "$REFS"
  fi
  echo "Failed to promote staged refs into ${REFS}" >&2
  exit 1
fi
rm -rf "$BACKUP"
PROMOTED=true
trap - EXIT INT TERM
prune_when_refs_complete

echo "Refs ready under ${REFS} (game ${GAME_VER}, BSML ${BSML_VER}, SiraUtil ${SIRA_VER})"