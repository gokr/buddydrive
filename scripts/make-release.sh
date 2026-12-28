#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
version=$(sed -n 's/^version = "\(.*\)"/\1/p' buddydrive.nimble | head -1)
arch=$(dpkg --print-architecture)
root="release"
stage="$root/buddydrive-$version-linux-$arch"
rm -rf "$root"
mkdir -p "$stage/bin" "$stage/share/applications" "$stage/share/icons/hicolor" "$stage/share/doc/buddydrive"
for size in 48 128 256 512; do
  mkdir -p "$stage/share/icons/hicolor/${size}x${size}/apps"
  cp "icons/hicolor/${size}x${size}/apps/buddydrive.png" "$stage/share/icons/hicolor/${size}x${size}/apps/"
done
cp buddydrive.desktop "$stage/share/applications/"
cp bin/buddydrive bin/buddydrive-gui "$stage/bin/"
cp README.md CHANGELOG.md LICENSE "$stage/share/doc/buddydrive/"
cp docs/*.md "$stage/share/doc/buddydrive/"
cp debian/buddydrive.1 debian/buddydrive-gui.1 "$stage/share/doc/buddydrive/"
mkdir -p "$stage/share/man/man1"
cp debian/buddydrive.1 debian/buddydrive-gui.1 "$stage/share/man/man1/"
tar -C "$root" -czf "$root/buddydrive-$version-linux-$arch.tar.gz" "buddydrive-$version-linux-$arch"
rm -rf "$stage"
for extra in "$@"; do
  if [ -f "$extra" ]; then
    cp "$extra" "$root/"
  else
    echo "Missing release artifact: $extra" >&2
    exit 1
  fi
done
cd "$root"
sha256sum ./* > SHA256SUMS
echo "Release $version artifacts:"
ls -lh
