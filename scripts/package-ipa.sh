#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
BUNDLE_ID="${BUNDLE_ID:-com.fahad.tarjimli}"
DERIVED="$ROOT/build/DerivedData-ipa"
STAGE="$ROOT/build/ipa"
OUT="$ROOT/build/TarjimLi.ipa"

if [ "${BUILD_CHIAKIKIT:-1}" = "1" ] && [ ! -d "Frameworks/ChiakiKit.xcframework" ]; then
    scripts/build-chiaki.sh || echo "Continuing with native Swift PS5 engine..."
fi

if [ -d "Frameworks/ChiakiKit.xcframework" ] && ! grep -q "ChiakiKit.xcframework" project.yml; then
    python3 -c '
with open("project.yml", "r") as f: s = f.read()
s = s.replace("    sources:\n      - App\n", "    sources:\n      - App\n    dependencies:\n      - framework: Frameworks/ChiakiKit.xcframework\n        embed: false\n")
with open("project.yml", "w") as f: f.write(s)
'
fi

if command -v xcodegen >/dev/null 2>&1; then
    xcodegen generate
fi

xcodebuild -project TarjimLi.xcodeproj -scheme TarjimLi -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$DERIVED" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM="" \
    TARJIMLI_BUNDLE_ID="$BUNDLE_ID" \
    MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    build

rm -rf "$STAGE" "$OUT"
mkdir -p "$STAGE/Payload"
cp -R "$DERIVED/Build/Products/Release-iphoneos/TarjimLi.app" "$STAGE/Payload/"
(cd "$STAGE" && zip -qry "$OUT" Payload)
echo "Successfully built unsigned IPA at: $OUT"
