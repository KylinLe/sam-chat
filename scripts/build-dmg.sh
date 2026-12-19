#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/dist/SAM Chat.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
DMG="$ROOT/dist/SAM-Chat-${VERSION}.dmg"
STAGING="$ROOT/.cache/dmg-staging"

if [[ ! -d "$APP" ]]; then
    echo "Missing '$APP'. Run scripts/build-app.sh release first." >&2
    exit 1
fi

/usr/bin/codesign --verify --deep --strict "$APP"

if [[ -e "$STAGING" ]]; then
    rm -rf "$STAGING"
fi
mkdir -p "$STAGING"

ditto "$APP" "$STAGING/SAM Chat.app"
ln -s /Applications "$STAGING/Applications"
cp "$ROOT/Resources/AppIcon.icns" "$STAGING/.VolumeIcon.icns"

cat > "$STAGING/安装说明.txt" <<'TXT'
安装 SAM Chat

1. 将 SAM Chat.app 拖到右侧的 Applications 文件夹。
2. 推出磁盘映像，然后从“应用程序”文件夹启动 SAM Chat。
3. 首次启动会弹出 API Key 本机存储风险提示。请阅读后继续，并在设置页粘贴或导入 API Key。

本构建为本机 ad-hoc 签名，未做 Apple 公证。如果 macOS 阻止打开，请前往
“系统设置 → 隐私与安全性”，选择“仍要打开”。

卸载：退出 SAM Chat，将 SAM Chat.app 从应用程序移入废纸篓，
并删除 ~/Library/Application Support/SAM Chat 与偏好设置 com.kylinle.samchat。
TXT

/usr/bin/SetFile -a C "$STAGING"

if [[ -e "$DMG" ]]; then
    rm -f "$DMG"
fi

/usr/bin/hdiutil create \
    -volname "SAM Chat" \
    -srcfolder "$STAGING" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "$DMG" >/dev/null
/usr/bin/hdiutil verify "$DMG" >/dev/null

HASH="$(/usr/bin/shasum -a 256 "$DMG" | /usr/bin/awk '{print $1}')"
printf '%s  %s\n' "$HASH" "$(/usr/bin/basename "$DMG")" > "${DMG%.dmg}.sha256"

echo "Built: $DMG"
echo "SHA-256: $HASH"
