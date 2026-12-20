#!/usr/bin/env bash
# Generates the ISO metadata files for the modified casper layer into build/isometa/:
#   minimal.manifest, minimal.manifest.full, minimal.standard.manifest(.full),
#   install-sources.yaml, md5sum.txt
# Run from the host after build-layer.sh (needs build/rootfs for the dpkg database
# and build/meta/md5sum.txt from the stock ISO).
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJ"

SRC=build/newlayer
OUT=build/isometa
ROOTFS=build/rootfs
mkdir -p "$OUT"
ORIG_MD5=build/meta/md5sum.txt

BASE_SIZE=$(cat "$SRC/minimal.size")
STD_SIZE=$(cat "$SRC/minimal.standard.size")
FULL_SIZE=$((BASE_SIZE + STD_SIZE))
cp "$SRC/minimal.size" "$OUT/minimal.size"
cp "$SRC/minimal.standard.size" "$OUT/minimal.standard.size"

[ -f "$ORIG_MD5" ] || { echo "Missing $ORIG_MD5"; exit 1; }

echo "[meta] package manifests"
dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${Package}\t${Version}\n' 2>/dev/null | LC_ALL=C sort > "$OUT/minimal.manifest"
cp "$OUT/minimal.manifest" "$OUT/minimal.manifest.full"
: > "$OUT/minimal.standard.manifest"
: > "$OUT/minimal.standard.manifest.full"
wc -l "$OUT/minimal.manifest"
[ -s "$OUT/minimal.manifest" ] || { echo "ERROR: empty package manifest (is build/rootfs present?)"; exit 1; }

echo "[meta] install-sources.yaml"
cat > "$OUT/install-sources.yaml" <<EOF
kernel:
  default: linux-generic-hwe-26.04
sources:
- default: true
  description:
    en: Ubuntu Desktop with Hyprland and Illogical Impulse.
  id: ubuntu-desktop
  locale_support: langpack
  name:
    en: Ubuntu Desktop (Hyprland + Illogical Impulse)
  path: minimal.squashfs
  preinstalled_langs:
  - de
  - en
  - es
  - fr
  - it
  - pt
  - ru
  - zh
  - ''
  size: $FULL_SIZE
  type: fsimage-layered
  variant: desktop
  variations:
    standard:
      path: minimal.squashfs
      size: $FULL_SIZE
- default: false
  description:
    en: A minimal but usable Ubuntu Desktop.
  id: ubuntu-desktop-minimal
  locale_support: langpack
  name:
    en: Ubuntu Desktop (minimized)
  path: minimal.squashfs
  preinstalled_langs:
  - de
  - en
  - es
  - fr
  - it
  - pt
  - ru
  - zh
  - ''
  size: $FULL_SIZE
  type: fsimage-layered
  variant: desktop
version: 2
EOF

echo "[meta] md5sum.txt"
# Start from the stock list and replace checksums of modified files.
cp "$ORIG_MD5" "$OUT/md5sum.txt"
update_md5() {
  local iso_path="$1" file="$2"
  local sum
  sum=$(md5sum "$file" | awk '{print $1}')
  local tmp
  tmp=$(mktemp)
  awk -v p="$iso_path" -v s="$sum" 'BEGIN{done=0} $2==p {print s "  " p; done=1; next} {print} END{if(!done) print s "  " p}' "$OUT/md5sum.txt" > "$tmp"
  mv "$tmp" "$OUT/md5sum.txt"
}
update_md5 "./casper/minimal.squashfs" "$SRC/minimal.squashfs"
update_md5 "./casper/minimal.standard.squashfs" "$SRC/minimal.standard.squashfs"
update_md5 "./casper/minimal.size" "$SRC/minimal.size"
update_md5 "./casper/minimal.standard.size" "$SRC/minimal.standard.size"
update_md5 "./casper/minimal.manifest" "$OUT/minimal.manifest"
update_md5 "./casper/minimal.manifest.full" "$OUT/minimal.manifest.full"
update_md5 "./casper/minimal.standard.manifest" "$OUT/minimal.standard.manifest"
update_md5 "./casper/minimal.standard.manifest.full" "$OUT/minimal.standard.manifest.full"
update_md5 "./casper/install-sources.yaml" "$OUT/install-sources.yaml"
grep -E 'minimal(\.standard)?\.(squashfs|size|manifest)|install-sources' "$OUT/md5sum.txt"
wc -l "$OUT/md5sum.txt"

echo "[meta] done"
