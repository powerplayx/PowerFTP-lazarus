#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

ARCH="${ARCH:-$(uname -m)}"
VERSION="$(sed -n "s/^[[:space:]]*PowerFTPVersion[[:space:]]*=[[:space:]]*'\([^']*\)'.*/\1/p" \
  src/PowerFTP.Types.pas | head -n 1)"

if [[ -z "$VERSION" ]]; then
  echo "Could not read PowerFTPVersion from src/PowerFTP.Types.pas." >&2
  exit 1
fi

BINARY="${BINARY:-$ROOT/dist/PowerFTP}"
if [[ ! -x "$BINARY" ]]; then
  echo "dist/PowerFTP is missing. Run ./build.sh first." >&2
  exit 1
fi

APPIMAGE_TOOL="${APPIMAGE_TOOL:-}"
if [[ -z "$APPIMAGE_TOOL" ]]; then
  if command -v appimagetool >/dev/null 2>&1; then
    APPIMAGE_TOOL="$(command -v appimagetool)"
  else
    echo "appimagetool was not found. Install it or set APPIMAGE_TOOL." >&2
    exit 1
  fi
fi

APPDIR="$ROOT/build/PowerFTP.AppDir"
OUTPUT="$ROOT/dist/PowerFTP-${VERSION}-${ARCH}.AppImage"

rm -rf "$APPDIR"
install -d "$APPDIR/usr/bin/assets" \
  "$APPDIR/usr/share/applications" \
  "$APPDIR/usr/share/doc/powerftp"

install -m 755 "$BINARY" "$APPDIR/usr/bin/PowerFTP"
install -m 644 assets/powerftp.ico assets/powerftp*.png "$APPDIR/usr/bin/assets/"
install -m 644 assets/cacert.pem "$APPDIR/usr/bin/cacert.pem"

for size in 16 32 48 64 128 256; do
  install -d "$APPDIR/usr/share/icons/hicolor/${size}x${size}/apps"
  install -m 644 "assets/powerftp-${size}.png" \
    "$APPDIR/usr/share/icons/hicolor/${size}x${size}/apps/powerftp.png"
done

install -m 644 assets/powerftp.png "$APPDIR/powerftp.png"
ln -sf powerftp.png "$APPDIR/.DirIcon"

install -m 644 README.md LICENSE THIRD-PARTY-NOTICES.md "$APPDIR/usr/share/doc/powerftp/"
install -m 644 assets/MPL-2.0.txt \
  "$APPDIR/usr/share/doc/powerftp/MPL-2.0.txt"
install -m 644 dist/licenses/OpenSSL-LICENSE.txt \
  "$APPDIR/usr/share/doc/powerftp/OpenSSL-LICENSE.txt"

sed "s/^\[Desktop Entry\]$/[Desktop Entry]\nX-AppImage-Version=${VERSION}/" \
  packaging/linux/powerftp.desktop > "$APPDIR/powerftp.desktop"
chmod 644 "$APPDIR/powerftp.desktop"
install -m 644 "$APPDIR/powerftp.desktop" \
  "$APPDIR/usr/share/applications/powerftp.desktop"

if command -v desktop-file-validate >/dev/null 2>&1; then
  desktop-file-validate "$APPDIR/powerftp.desktop"
fi

install -m 755 packaging/linux/AppRun "$APPDIR/AppRun"

rm -f "$OUTPUT"
ARCH="$ARCH" "$APPIMAGE_TOOL" --no-appstream "$APPDIR" "$OUTPUT"
echo "Built: $OUTPUT"
