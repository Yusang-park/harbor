#!/bin/zsh
# Builds dist/Harbor.app. Run scripts/build-engine.sh once first.
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release --product Harbor
app=dist/Harbor.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/Harbor "$app/Contents/MacOS/Harbor"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/tmux.conf Resources/theme.conf Resources/AppIcon.icns "$app/Contents/Resources/"
cp -R Resources/voice "$app/Contents/Resources/voice"
cp -R vendor/ghostty/zig-out/share/ghostty "$app/Contents/Resources/ghostty"
cp -R vendor/ghostty/zig-out/share/terminfo "$app/Contents/Resources/terminfo"
mkdir -p "$app/Contents/Resources/fonts"
cp vendor/ghostty/src/font/res/JetBrainsMonoNerdFont-{Regular,Bold}.ttf "$app/Contents/Resources/fonts/"
# A real identity, not an ad-hoc one: macOS remembers what Harbor was allowed only while the signature stays the same.
codesign --force --sign "Apple Distribution: Fromband LLC (64NXRW6CQ9)" "$app"
echo "Built $PWD/$app"
