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

refs_stamp_basename() {
  echo ".cursor-refs-stamp.json"
}

refs_expected_stamp() {
  local manifest="${1:?}"
  jq -c '{
    gameVersion: .gameVersion,
    bsml: (.dependsOn.BeatSaberMarkupLanguage | ltrimstr("^")),
    siraUtil: (.dependsOn.SiraUtil | ltrimstr("^"))
  }' "$manifest"
}

# Paths required for a complete stripped reference tree (stamp is checked separately).
refs_required_relative_paths() {
  cat <<'EOF'
Beat Saber_Data/Managed/UnityEngine.dll
Beat Saber_Data/Managed/BeatmapCore.dll
Beat Saber_Data/Managed/Main.dll
Plugins/BSML.dll
Plugins/SiraUtil.dll
EOF
}

refs_tree_has_required_files() {
  local refs_dir="${1:?}"
  local rel
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    [[ -f "${refs_dir}/${rel}" ]] || return 1
  done < <(refs_required_relative_paths)
}

refs_are_complete() {
  local root="${1:?}"
  local manifest="${2:?}"
  local refs stamp expected
  refs="$(refs_root "$root")"
  stamp="$(refs_stamp_file "$root")"

  refs_tree_has_required_files "$refs" || return 1
  [[ -f "$stamp" ]] || return 1

  expected="$(refs_expected_stamp "$manifest")"
  [[ "$(tr -d '[:space:]' < "$stamp")" == "$(echo "$expected" | tr -d '[:space:]')" ]]
}