#!/bin/bash
# Build the Rust FFI layer for iOS and regenerate the Swift bindings.
#
# Usage:
#   ./build-ios.sh              # debug build for device (aarch64-apple-ios)
#   ./build-ios.sh release      # release build for device
#   ./build-ios.sh simulator    # debug build for Apple Silicon simulator
#
# Requirements:
#   - rustup (with network access for the target download)
#   - Xcode / XcodeGen on macOS for the final app build

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FFI_DIR="$SCRIPT_DIR/loneecho-ffi"
OUT_DIR="$SCRIPT_DIR/LoneEcho/LoneEcho/Generated"

MODE="${1:-device}"
RELEASE_FLAG=""

case "$MODE" in
    device)
        TARGET="aarch64-apple-ios"
        ;;
    release)
        TARGET="aarch64-apple-ios"
        RELEASE_FLAG="--release"
        ;;
    simulator)
        # 模拟器只能跑在与宿主机同架构的模拟器里；Rust 已移除 x86_64-apple-ios-sim，
        # 所以模拟器构建需要 Apple Silicon Mac。
        if [ "$(uname -m)" = "arm64" ]; then
            TARGET="aarch64-apple-ios-sim"
        else
            echo "Simulator builds require an Apple Silicon Mac (Rust no longer ships x86_64-apple-ios-sim)."
            exit 1
        fi
        ;;
    *)
        echo "Usage: $0 [device|release|simulator]"
        exit 1
        ;;
esac

CONFIG="debug"
if [ -n "$RELEASE_FLAG" ]; then
    CONFIG="release"
fi

echo "==> Ensuring Rust target $TARGET is installed"
rustup target add "$TARGET"

echo "==> Building loneecho-ffi ($CONFIG) for $TARGET"
cd "$FFI_DIR"
cargo build --locked -p loneecho-ffi --target "$TARGET" $RELEASE_FLAG

LIB_PATH="$FFI_DIR/target/$TARGET/$CONFIG/libloneecho_ffi.a"
if [ ! -f "$LIB_PATH" ]; then
    echo "Static library not found: $LIB_PATH"
    exit 1
fi

# 清掉旧缓存可能残留的动态库，保证 Xcode 链接的是静态库。
rm -f "$FFI_DIR/target/$TARGET/$CONFIG/libloneecho_ffi.dylib" \
      "$FFI_DIR/target/$TARGET/$CONFIG/libloneecho_ffi.so"

echo "==> Generating Swift bindings into $OUT_DIR"
mkdir -p "$OUT_DIR"
cargo run --locked --bin uniffi-bindgen -- \
    generate --library "$LIB_PATH" --language swift --no-format --out-dir "$OUT_DIR"

echo ""
echo "Done."
echo "  Static library : $LIB_PATH"
echo "  Swift bindings : $OUT_DIR/loneecho.swift"
echo "  C header       : $OUT_DIR/loneechoFFI.h + loneechoFFI.modulemap"
echo ""
echo "Next: generate the Xcode project with 'xcodegen generate' in ios/LoneEcho,"
echo "      then build the LoneEcho scheme in Xcode."
