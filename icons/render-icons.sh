#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
root=$(pwd)
render() {
  src=$root/$1
  dst=$root/$2
  size=$3
  mkdir -p "$(dirname "$dst")"
  inkscape "$src" --export-type=png --export-filename="$dst" --export-width="$size" >/dev/null 2>&1
}
for size in 48 128 256 512; do
  render icons/buddydrive.svg "icons/hicolor/${size}x${size}/apps/buddydrive.png" "$size"
done
render icons/buddydrive.svg icons/buddydrive.png 1024
render icons/buddydrive.svg icons/buddydrive-512.png 512
render icons/buddydrive-mark.svg icons/buddydrive-notext.png 512
mkdir -p website/dist/images
render icons/buddydrive.svg website/dist/images/logo.png 512
cp icons/buddydrive.svg website/dist/images/logo.svg
cp icons/buddydrive-wordmark.svg website/dist/images/wordmark.svg
render icons/buddydrive.svg website/dist/images/favicon.png 64
render icons/buddydrive.svg website/dist/images/apple-touch-icon.png 180
