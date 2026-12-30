#!/bin/zsh
# Builds dist/Harbor.app. Run scripts/build-engine.sh and scripts/build-tmux.sh once first.
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release --product Harbor
app=dist/Harbor.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Helpers" "$app/Contents/Frameworks"
cp .build/release/Harbor "$app/Contents/MacOS/Harbor"
cp vendor/tmux/tmux "$app/Contents/Helpers/tmux"
cp vendor/tmux/lib/*.dylib "$app/Contents/Frameworks/"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/tmux.conf Resources/theme.conf Resources/AppIcon.icns "$app/Contents/Resources/"
cp -R Resources/voice "$app/Contents/Resources/voice"
cp -R vendor/ghostty/zig-out/share/ghostty "$app/Contents/Resources/ghostty"
cp -R vendor/ghostty/zig-out/share/terminfo "$app/Contents/Resources/terminfo"
cp vendor/tmux/xterm-256color "$app/Contents/Resources/terminfo/78/"
mkdir -p "$app/Contents/Resources/fonts"
cp vendor/ghostty/src/font/res/JetBrainsMonoNerdFont-{Regular,Bold}.ttf "$app/Contents/Resources/fonts/"
cp -R vendor/tmux/licenses "$app/Contents/Resources/licenses"
cp vendor/ghostty/LICENSE "$app/Contents/Resources/licenses/ghostty.txt"
# A real identity, not an ad-hoc one: macOS remembers what Harbor was allowed only while the signature stays the same.
identity="Apple Distribution: Fromband LLC (64NXRW6CQ9)"
codesign --force --sign "$identity" "$app"/Contents/Frameworks/*.dylib "$app/Contents/Helpers/tmux"
codesign --force --sign "$identity" "$app"
echo "Built $PWD/$app"
