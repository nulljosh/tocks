#!/bin/sh
# Builds build/tocks_<version>_all.deb. Needs dpkg-deb.
set -eu
cd "$(dirname "$0")/.."

version=$(sed -n "s/.*VERSION = '\([0-9.]*\)'.*/\1/p" lib.js)
[ -n "$version" ] || { echo 'no VERSION in lib.js' >&2; exit 1; }
root=build/deb
rm -rf "$root"

install -Dm755 linux/tocks "$root/usr/bin/tocks"
install -Dm644 linux/com.jaybulb.Tocks.desktop "$root/usr/share/applications/com.jaybulb.Tocks.desktop"
install -Dm644 linux/com.jaybulb.Tocks.metainfo.xml "$root/usr/share/metainfo/com.jaybulb.Tocks.metainfo.xml"
install -Dm644 icon.svg "$root/usr/share/icons/hicolor/scalable/apps/com.jaybulb.Tocks.svg"
install -Dm644 LICENSE "$root/usr/share/doc/tocks/copyright"

mkdir -p "$root/DEBIAN"
cat > "$root/DEBIAN/control" <<EOF
Package: tocks
Version: $version
Architecture: all
Maintainer: nulljosh <noreply@jaybulb.com>
Depends: python3, python3-gi, gir1.2-gtk-4.0, gir1.2-webkit-6.0, gstreamer1.0-plugins-good
Section: utils
Priority: optional
Homepage: https://tocks.jaybulb.com
Description: World clocks, alarms, a stopwatch and timers
 The Tocks web app in its own window.
EOF

dpkg-deb --build --root-owner-group "$root" "build/tocks_${version}_all.deb"
