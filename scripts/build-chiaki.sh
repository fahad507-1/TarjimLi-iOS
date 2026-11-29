#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${CONFIG:-Release}"
MIN_IOS="${MIN_IOS:-17.0}"
SLICES="${SLICES:-ios}"
BUILD="$ROOT/build/chiakikit"
OUT="$ROOT/Frameworks/ChiakiKit.xcframework"

if [ ! -d "$ROOT/vendor/chiaki-ng/lib" ]; then
    echo "Fetching pinned chiaki-ng, mbedtls, and opus sources..."
    mkdir -p "$ROOT/vendor"
    if [ ! -d "$ROOT/vendor/chiaki-ng" ]; then
        git clone https://github.com/streetpea/chiaki-ng.git "$ROOT/vendor/chiaki-ng"
        git -C "$ROOT/vendor/chiaki-ng" checkout 43728af2e639fecb8a7af1cd68c29820a40de973
        git -C "$ROOT/vendor/chiaki-ng" submodule update --init --depth 1 third-party/nanopb third-party/gf-complete third-party/jerasure
    fi
    if [ ! -d "$ROOT/vendor/mbedtls" ]; then
        git clone https://github.com/Mbed-TLS/mbedtls.git "$ROOT/vendor/mbedtls"
        git -C "$ROOT/vendor/mbedtls" checkout 82e69999f91126589a28b70dd75b69fbcabe2711
        git -C "$ROOT/vendor/mbedtls" submodule update --init --depth 1 framework
    fi
    if [ ! -d "$ROOT/vendor/opus" ]; then
        git clone https://github.com/xiph/opus.git "$ROOT/vendor/opus"
        git -C "$ROOT/vendor/opus" checkout 22244de5a79bd1d6d623c32e72bf1954b56235be
    fi
fi

build_slice() {
    local name="$1" sysroot="$2"
    local dir="$BUILD/$name"
    cmake -S "$ROOT/ChiakiKit" -B "$dir" -G Ninja \
        -DCMAKE_SYSTEM_NAME=iOS \
        -DCMAKE_OSX_SYSROOT="$sysroot" \
        -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DCMAKE_OSX_DEPLOYMENT_TARGET="$MIN_IOS" \
        -DCMAKE_BUILD_TYPE="$CONFIG" \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 >/dev/null
    cmake --build "$dir"
    local libs
    libs=$(find "$dir" -name '*.a' ! -name 'libChiakiKit.a')
    libtool -static -no_warning_for_no_symbols -o "$dir/libChiakiKit.a" $libs
}

XCF_ARGS=()
for slice in $SLICES; do
    case "$slice" in
    ios) build_slice ios iphoneos ;;
    sim) build_slice sim iphonesimulator ;;
    *) echo "Unknown slice '$slice'" >&2; exit 1 ;;
    esac
done

HDR="$BUILD/headers"
rm -rf "$HDR"
mkdir -p "$HDR"
cp "$ROOT/ChiakiKit/include/ck_bridge.h" "$HDR/"
cat > "$HDR/module.modulemap" <<'EOF'
module ChiakiKit {
    header "ck_bridge.h"
    export *
}
EOF

for slice in $SLICES; do
    XCF_ARGS+=(-library "$BUILD/$slice/libChiakiKit.a" -headers "$HDR")
done

rm -rf "$OUT"
mkdir -p "$(dirname "$OUT")"
xcodebuild -create-xcframework "${XCF_ARGS[@]}" -output "$OUT" >/dev/null
echo "Built $OUT ($SLICES)"
