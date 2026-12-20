#!/usr/bin/env bash
# Yeni bir Unity WebGL ZIP'ini uygulamaya aktarır:  ./scripts/sync_game.sh YeniOyun.zip
set -euo pipefail
ZIP="${1:?Kullanım: $0 <WebGL.zip>}"
DEST="$(cd "$(dirname "$0")/.." && pwd)/BursaRay/Game"
TMP="$(mktemp -d)"
unzip -q "$ZIP" -d "$TMP"
# ZIP içinde tek bir üst klasör varsa içine gir
if [ ! -e "$TMP/index.html" ] && [ "$(ls -1 "$TMP" | wc -l)" -eq 1 ]; then TMP="$TMP/$(ls -1 "$TMP")"; fi
"$(dirname "$0")/verify_game.sh" "$TMP"
rm -rf "$DEST" && mkdir -p "$DEST" && cp -R "$TMP"/. "$DEST"/
echo "Oyun güncellendi: $DEST  (Xcode'da Product > Clean Build Folder önerilir)"
