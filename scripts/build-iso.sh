#!/usr/bin/env bash
# Build the final bootable ISO from the stock Ubuntu 26.10 ISO by replaying its
# boot equipment and replacing the layered casper squashfs content.
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJ"

ISO_ORIG="$PROJ/ubuntu-26.10-desktop-amd64.iso"
ISO_NEW="$PROJ/ubuntu-26.10-hyprland-ii-amd64.iso"
ISO_TMP="$ISO_NEW.tmp"
NL="$PROJ/build/newlayer"
META="$PROJ/build/isometa"

check_boot() {
  local img="$1" info
  if ! info="$(xorriso -indev "$img" -report_el_torito plain 2>&1)"; then
    echo "ERROR: xorriso cannot read $img"
    return 1
  fi
  case "$info" in *"El Torito boot img :"*BIOS*) ;; *) echo "ERROR: $img has no BIOS boot image"; return 1 ;; esac
  case "$info" in *"El Torito boot img :"*UEFI*) ;; *) echo "ERROR: $img has no UEFI boot image"; return 1 ;; esac
}

[ -f "$ISO_ORIG" ] || { echo "Missing $ISO_ORIG: the stock Ubuntu ISO is required for its boot equipment"; exit 1; }
check_boot "$ISO_ORIG" || exit 1

for f in minimal.squashfs minimal.standard.squashfs; do
  [ -f "$NL/$f" ] || { echo "Missing $NL/$f (run build-layer.sh first)"; exit 1; }
done
for f in minimal.size minimal.standard.size minimal.manifest minimal.manifest.full \
         minimal.standard.manifest minimal.standard.manifest.full install-sources.yaml md5sum.txt; do
  [ -f "$META/$f" ] || { echo "Missing $META/$f (run make-iso-meta.sh first)"; exit 1; }
done

echo "[iso] build $ISO_NEW with xorriso (boot equipment replayed from the stock ISO)"
rm -f "$ISO_TMP"
trap 'rm -f "$ISO_TMP"' EXIT
xorriso \
  -indev "$ISO_ORIG" \
  -outdev "$ISO_TMP" \
  -overwrite on \
  -volid "Ubuntu-Hyprland-II 26.10 amd64" \
  -boot_image any replay \
  -update "$NL/minimal.squashfs" /casper/minimal.squashfs \
  -update "$NL/minimal.standard.squashfs" /casper/minimal.standard.squashfs \
  -update "$META/minimal.size" /casper/minimal.size \
  -update "$META/minimal.standard.size" /casper/minimal.standard.size \
  -update "$META/minimal.manifest" /casper/minimal.manifest \
  -update "$META/minimal.manifest.full" /casper/minimal.manifest.full \
  -update "$META/minimal.standard.manifest" /casper/minimal.standard.manifest \
  -update "$META/minimal.standard.manifest.full" /casper/minimal.standard.manifest.full \
  -update "$META/install-sources.yaml" /casper/install-sources.yaml \
  -update "$META/md5sum.txt" /md5sum.txt \
  -commit -end

check_boot "$ISO_TMP" || exit 1
mv -f "$ISO_TMP" "$ISO_NEW"
trap - EXIT

echo "[iso] done"
ls -lh "$ISO_ORIG" "$ISO_NEW"
