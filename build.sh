#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAZARUS_DIR="${LAZARUS_DIR:-$HOME/Lazarus}"
LAZBUILD="${LAZBUILD:-$LAZARUS_DIR/lazbuild}"

PROJECT_ARGS=()
if [[ -x "$LAZBUILD" ]]; then
  PROJECT_ARGS+=(--lazarusdir="$LAZARUS_DIR")
elif command -v lazbuild >/dev/null 2>&1; then
  LAZBUILD="$(command -v lazbuild)"
else
  echo "lazbuild was not found. Set LAZARUS_DIR to a Lazarus installation that includes GTK3 units." >&2
  exit 1
fi

cd "$ROOT"
mkdir -p dist/assets

"$LAZBUILD" "${PROJECT_ARGS[@]}" --ws=gtk3 PowerFTP.lpi

cp -f assets/powerftp.ico assets/powerftp.png assets/powerftp-*.png dist/assets/
cp -f assets/cacert.pem dist/
cp -f LICENSE THIRD-PARTY-NOTICES.md dist/
mkdir -p dist/licenses
cp -f assets/MPL-2.0.txt dist/licenses/MPL-2.0.txt
echo "Built: $ROOT/dist/PowerFTP"
