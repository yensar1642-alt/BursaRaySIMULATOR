#!/usr/bin/env bash
# İMZASIZ .ipa üretir (Apple hesabı gerekmez). Yalnızca macOS + Xcode'da çalışır.
# Çıktı: build/BursaRay-unsigned.ipa  -> AltStore / Sideloadly / TrollStore vb. ile imzalanıp kurulabilir.
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build && mkdir -p build
xcodebuild archive \
  -project BursaRay.xcodeproj -scheme BursaRay -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/BursaRay.xcarchive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
mkdir -p build/ipa/Payload
cp -R build/BursaRay.xcarchive/Products/Applications/BursaRay.app build/ipa/Payload/
(cd build/ipa && zip -qry ../BursaRay-unsigned.ipa Payload)
echo "Hazır: build/BursaRay-unsigned.ipa"
