#!/usr/bin/env bash
# Game/ klasörünün bu kabukla çalışabileceğini denetler (derleme öncesi hızlı kontrol).
set -euo pipefail
G="${1:-$(dirname "$0")/../BursaRay/Game}"
fail=0
need() { [ -e "$G/$1" ] && echo "tamam   $1" || { echo "EKSİK   $1"; fail=1; }; }
need index.html
# index.html içindeki Build/... ve StreamingAssets başvurularını oku
for f in $(grep -oE '(dataUrl|frameworkUrl|codeUrl|symbolsUrl|workerUrl):[[:space:]]*"[^"]+"' "$G/index.html" | sed -E 's/.*"([^"]+)"/\1/'); do need "$f"; done
src=$(grep -oE 'src="[^"]+\.js"' "$G/index.html" | sed -E 's/src="([^"]+)"/\1/' || true)
for f in $src; do need "$f"; done
# Sıkıştırma denetimi: bu kabuk sıkıştırılmamış (Decompression Fallback gerektirmeyen) yapıları servis eder.
for f in "$G"/Build/*.unityweb "$G"/Build/*.br "$G"/Build/*.gz; do
  [ -e "$f" ] || continue
  case "$f" in
    *.br|*.gz) echo "SIKIŞTIRILMIŞ ($f): Unity'de Build Settings > Compression Format = Disabled ile yeniden dışa aktarın."; fail=1;;
    *.wasm.unityweb) [ "$(head -c4 "$f" | xxd -p)" = "0061736d" ] && echo "tamam   $(basename "$f") sıkıştırılmamış wasm" || { echo "SIKIŞTIRILMIŞ: $f"; fail=1; };;
    *.data.unityweb) [ "$(head -c12 "$f")" = "UnityWebData" ] && echo "tamam   $(basename "$f") sıkıştırılmamış veri" || { echo "SIKIŞTIRILMIŞ: $f"; fail=1; };;
    *.js.unityweb)   head -c3 "$f" | grep -q 'var' && echo "tamam   $(basename "$f") sıkıştırılmamış JS" || { echo "SIKIŞTIRILMIŞ: $f"; fail=1; };;
  esac
done
[ $fail -eq 0 ] && echo "Sonuç: Game klasörü uygun." || { echo "Sonuç: SORUN VAR."; exit 1; }
