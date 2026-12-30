#!/bin/zsh
# Fetches Ghostty and Zig into vendor/ and builds the terminal engine with Harbor's patch.
# Needs Xcode and its Metal toolchain: xcodebuild -downloadComponent MetalToolchain
set -euo pipefail
cd "${0:A:h}/.."
mkdir -p vendor
[[ -d vendor/ghostty ]] || git clone --depth 1 --branch v1.4.0 https://github.com/ghostty-org/ghostty.git vendor/ghostty
if [[ ! -x vendor/zig/zig ]]; then
  curl -fsSLo vendor/zig.tar.xz https://ziglang.org/download/0.17.0/zig-aarch64-macos-0.17.0.tar.xz
  echo "b607e9b9234790a008116ae5bdb71c6243b84b9fb42a53a9e70fde41c06c536a  vendor/zig.tar.xz" | shasum -a 256 -c
  mkdir -p vendor/zig
  tar xf vendor/zig.tar.xz -C vendor/zig --strip-components 1
  rm vendor/zig.tar.xz
fi
cd vendor/ghostty
# Without the patch, closing a terminal that is printing can freeze Harbor for good.
git checkout -q -- src
git apply ../../patches/ghostty-close-freeze.patch
# Sentry's crash handler is left out: sessions inherit it, so any program that crashed in one ended Harbor too.
../zig/zig build -Demit-xcframework=true -Dxcframework-target=native -Demit-macos-app=false -Demit-exe=false -Doptimize=ReleaseFast -Dsentry=false
