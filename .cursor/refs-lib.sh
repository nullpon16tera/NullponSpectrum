#!/usr/bin/env bash
# Shared helpers for Beat Saber mod reference layout under Refs/

refs_root() {
  local root="${1:?}"
  echo "${root}/Refs"
}

refs_stamp_file() {
  local root="${1:?}"
  echo "$(refs_root "$root")/.cursor-refs-stamp.json"
}

refs_expected_stamp() {
  local manifest="${1:?}"
  jq -c '{
    gameVersion: .gameVersion,
    bsml: (.dependsOn.BeatSaberMarkupLanguage | ltrimstr("^")),
    siraUtil: (.dependsOn.SiraUtil | ltrimstr("^"))
  }' "$manifest"
}

refs_are_complete() {
  local root="${1:?}"
  local manifest="${2:?}"
  local refs stamp expected
  refs="$(refs_root "$root")"
  stamp="$(refs_stamp_file "$root")"

  [[ -f "${refs}/Beat Saber_Data/Managed/UnityEngine.dll" ]] || return 1
  [[ -f "${refs}/Plugins/BSML.dll" ]] || return 1
  [[ -f "${refs}/Plugins/SiraUtil.dll" ]] || return 1
  [[ -f "$stamp" ]] || return 1

  expected="$(refs_expected_stamp "$manifest")"
  [[ "$(tr -d '[:space:]' < "$stamp")" == "$(echo "$expected" | tr -d '[:space:]')" ]]
}