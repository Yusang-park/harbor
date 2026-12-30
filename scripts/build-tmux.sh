#!/bin/zsh
# Fetches tmux into vendor/ and builds it with Harbor's patch, which lets a large image reach the terminal whole.
# Needs Homebrew's libevent, ncurses, utf8proc and pkgconf, which its tmux brings along.
set -euo pipefail
cd "${0:A:h}/.."
version=3.7b
brew=$(brew --prefix)
rm -rf vendor/tmux
mkdir -p vendor/tmux/source vendor/tmux/lib
curl -fsSLo vendor/tmux.tar.gz https://github.com/tmux/tmux/releases/download/$version/tmux-$version.tar.gz
echo "87f2e99e3b685973f2ca002ffd6ed7e51a5744f7009daae5a15670b6d532db96  vendor/tmux.tar.gz" | shasum -a 256 -c
tar xf vendor/tmux.tar.gz -C vendor/tmux/source --strip-components 1
rm vendor/tmux.tar.gz
patch -d vendor/tmux/source -p1 < patches/tmux-passthrough-timer.patch
export PKG_CONFIG_PATH=$brew/opt/ncurses/lib/pkgconfig:$brew/opt/libevent/lib/pkgconfig:$brew/opt/utf8proc/lib/pkgconfig
# Harbor runs on macOS 14, so a call to anything newer fails the build.
export MACOSX_DEPLOYMENT_TARGET=14.0
(cd vendor/tmux/source && ./configure --enable-sixel --enable-utf8proc --sysconfdir=$brew/etc && make -j6 CFLAGS="-O2 -Werror=unguarded-availability -Werror=unguarded-availability-new")
cp vendor/tmux/source/tmux vendor/tmux/tmux
# The libraries go into the app, so an upgrade in Homebrew cannot stop sessions from opening.
for library in $(otool -L vendor/tmux/tmux | awk -v brew=$brew 'index($1, brew) == 1 { print $1 }'); do
  cp -L $library vendor/tmux/lib/
  chmod u+w vendor/tmux/lib/${library:t}
  install_name_tool -id @rpath/${library:t} vendor/tmux/lib/${library:t}
  install_name_tool -change $library @executable_path/../Frameworks/${library:t} vendor/tmux/tmux
done
cp $brew/opt/ncurses/share/terminfo/78/xterm-256color vendor/tmux/
# What Harbor ships of others comes with their licenses.
mkdir vendor/tmux/licenses
cp vendor/tmux/source/COPYING vendor/tmux/licenses/tmux.txt
cp $brew/opt/libevent/LICENSE vendor/tmux/licenses/libevent.txt
cp $brew/opt/ncurses/COPYING vendor/tmux/licenses/ncurses.txt
cp $brew/opt/utf8proc/LICENSE.md vendor/tmux/licenses/utf8proc.txt
rm -rf vendor/tmux/source
echo "Built $PWD/vendor/tmux/tmux"
