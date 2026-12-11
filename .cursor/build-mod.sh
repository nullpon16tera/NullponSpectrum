#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
if [[ ! -d "${ROOT}/Refs/Beat Saber_Data" ]]; then
  bash "${ROOT}/.cursor/setup-beatsaber-refs.sh"
fi
dotnet build NullponSpectrum.sln -c Release /p:DefineConstants=CIBuild "$@"