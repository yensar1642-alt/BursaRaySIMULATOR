#!/usr/bin/env bash
# İMZALI .ipa üretir. Yalnızca macOS + Xcode; geçerli bir Apple Developer hesabı gerekir.
#   TEAM_ID=ABCDE12345 BUNDLE_ID=com.sirketiniz.bursaray ./scripts/build_ipa.sh development|ad-hoc|app-store
set -euo pipefail
cd "$(dirname "$0")/.."
METHOD="${1:-development}"
: "${TEAM_ID:?TEAM_ID ortam değişkenini ayarlayın (Apple Developer > Membership > Team ID)}"
: "${BUNDLE_ID:?BUNDLE_ID ortam değişkenini ayarlayın (ör. com.sirketiniz.bursaray)}"
case "$METHOD" in development|ad-hoc|app-store) ;; *) echo "Yöntem: development | ad-hoc | app-store"; exit 1;; esac

rm -rf build && mkdir -p build
sed "s/__TEAM_ID__/$TEAM_ID/g" "ExportOptions/$METHOD.plist" > build/ExportOptions.plist

xcodebuild archive \
  -project BursaRay.xcodeproj -scheme BursaRay -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/BursaRay.xcarchive \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID"

xcodebuild -exportArchive \
  -archivePath build/BursaRay.xcarchive \
  -exportOptionsPlist build/ExportOptions.plist \
  -exportPath build/export \
  -allowProvisioningUpdates

echo "Hazır: $(ls build/export/*.ipa)"
