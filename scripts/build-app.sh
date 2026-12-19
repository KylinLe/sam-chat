#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

CONFIGURATION="${1:-release}"
APP_NAME="SAM Chat"
EXECUTABLE_NAME="SAMChat"
BUNDLE_DIR="$ROOT/dist/$APP_NAME.app"

SDK="$("$ROOT/scripts/resolve-sdk.sh")"

export TMPDIR="$ROOT/.cache/tmp"
export CLANG_MODULE_CACHE_PATH="$ROOT/.cache/clang-module-cache"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH"

SWIFT_ARGS=(
    --scratch-path "$ROOT/.build"
    --cache-path "$ROOT/.cache/swiftpm/cache"
    --config-path "$ROOT/.cache/swiftpm/config"
    --security-path "$ROOT/.cache/swiftpm/security"
    --disable-sandbox
    --sdk "$SDK"
)

echo "Building $EXECUTABLE_NAME ($CONFIGURATION)…"
swift build \
    "${SWIFT_ARGS[@]}" \
    --product "$EXECUTABLE_NAME" \
    --configuration "$CONFIGURATION"

BIN_DIR="$(swift build "${SWIFT_ARGS[@]}" --configuration "$CONFIGURATION" --show-bin-path)"

if [[ -e "$BUNDLE_DIR" ]]; then
    case "$(cd "$ROOT" && realpath "$BUNDLE_DIR")" in
        "$ROOT/dist/SAM Chat.app") rm -rf "$BUNDLE_DIR" ;;
        *) echo "Refusing to replace unexpected path: $BUNDLE_DIR" >&2; exit 1 ;;
    esac
fi

mkdir -p "$BUNDLE_DIR/Contents/MacOS" "$BUNDLE_DIR/Contents/Resources"
cp "$BIN_DIR/$EXECUTABLE_NAME" "$BUNDLE_DIR/Contents/MacOS/$EXECUTABLE_NAME"
chmod +x "$BUNDLE_DIR/Contents/MacOS/$EXECUTABLE_NAME"
cp "$ROOT/Resources/Info.plist" "$BUNDLE_DIR/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$BUNDLE_DIR/Contents/Resources/AppIcon.icns"
cp "$ROOT/assets/menubar-icon.svg" "$BUNDLE_DIR/Contents/Resources/MenuBarIcon.svg"
printf 'APPL????' > "$BUNDLE_DIR/Contents/PkgInfo"

/usr/bin/plutil -lint "$BUNDLE_DIR/Contents/Info.plist" >/dev/null
/usr/bin/codesign --force --sign - --identifier com.kylinle.samchat "$BUNDLE_DIR" >/dev/null
/usr/bin/codesign --verify --deep --strict "$BUNDLE_DIR"

echo "Built: $BUNDLE_DIR"
