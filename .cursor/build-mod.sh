#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=refs-lib.sh
source "${ROOT}/.cursor/refs-lib.sh"
cd "$ROOT"

MANIFEST="${ROOT}/NullponSpectrum/manifest.json"
if ! refs_are_complete "$ROOT" "$MANIFEST"; then
  bash "${ROOT}/.cursor/setup-beatsaber-refs.sh"
fi
dotnet build NullponSpectrum.sln -c Release /p:DefineConstants=CIBuild "$@"