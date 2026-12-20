#!/bin/bash
# Runs as root inside the chroot (build/rootfs).
# Installs fonts, themes, cursors and helper binaries that are not packaged in Ubuntu.
set -euo pipefail

A=/mnt/ii-assets

echo "[assets] fonts"
mkdir -p /usr/local/share/fonts/ii
tar xJf "$A/fonts/JetBrainsMono.tar.xz" -C /usr/local/share/fonts/ii
rm -f /usr/local/share/fonts/ii/LICENSE /usr/local/share/fonts/ii/README.md 2>/dev/null || true
cp "$A/fonts/MaterialSymbolsRounded.ttf" "$A/fonts/MaterialSymbolsOutlined.ttf" \
   "$A/fonts/ReadexPro.ttf" "$A/fonts/Rubik.ttf" "$A/fonts/SpaceGrotesk.ttf" \
   "$A/fonts/Twemoji.Mozilla.ttf" /usr/local/share/fonts/ii/

echo "[assets] adw-gtk3 theme"
mkdir -p /usr/share/themes
tar xJf "$A/adw-gtk3.tar.xz" -C /usr/share/themes

echo "[assets] breeze-plus icons"
mkdir -p /usr/share/icons
cp -r "$A"/breeze-plus/src/breeze-plus* /usr/share/icons/
gtk-update-icon-cache -f -t /usr/share/icons/breeze-plus* >/dev/null 2>&1 || true

echo "[assets] Bibata cursor"
tar xJf "$A/Bibata-Modern-Classic.tar.xz" -C /usr/share/icons
find /usr/share/icons/Bibata-Modern-Classic -maxdepth 1 -type f -delete 2>/dev/null || true

echo "[assets] binaries"
install -m 0755 "$A/matugen" /usr/local/bin/matugen
install -m 0755 "$A/bin/hyprshot" /usr/local/bin/hyprshot

echo "[assets] refresh caches"
fc-cache -f >/dev/null 2>&1 || true

echo "[assets] done"
