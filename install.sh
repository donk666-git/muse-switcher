#!/bin/sh
set -eu
cd "$(dirname "$0")"
case "${1:-}" in
  ""|--build-only) ;;
  *) echo "Usage: ./install.sh [--build-only]" >&2; exit 2 ;;
esac
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "请先运行 xcode-select --install 安装命令行工具。" >&2
  exit 1
fi

name="Muse切换栏.app"
if [ -e "$name" ] || [ -L "$name" ]; then
  if [ -L "$name" ] || [ "$(plutil -extract CFBundleIdentifier raw "$name/Contents/Info.plist" 2>/dev/null || true)" != com.yoko.muse-switcher ]; then
    echo "目标位置有其他文件，请先移走 $name。" >&2
    exit 1
  fi
fi
temp=$(mktemp -d ./.build.XXXXXXXX)
trap 'if [ ! -e "$temp/previous" ]; then rm -rf "$temp"; fi' EXIT
app="$temp/$name"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
cp accounts.example.json "$app/Contents/Resources/"
echo "正在编译 Muse 切换栏…"
xcrun swiftc -O -target "$(uname -m)-apple-macos12.0" \
  Accounts.swift Layout.swift Switching.swift Bar.swift main.swift -o "$app/Contents/MacOS/Muse切换栏"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [ -e "$name" ]; then mv "$name" "$temp/previous"; fi
if ! mv "$app" "$name"; then
  if [ -e "$temp/previous" ]; then mv "$temp/previous" "$name"; fi
  exit 1
fi
rm -rf "$temp/previous"
echo "已生成 $PWD/$name"
if [ "${1:-}" != "--build-only" ]; then
  open "$name"
fi
