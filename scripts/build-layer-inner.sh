#!/bin/bash
# Runs as root inside a privileged Docker container (mounted at /proj).
# Packs build/rootfs as the new casper/minimal.squashfs layer and creates an
# empty minimal.standard.squashfs layer so the 3-layer live chain still works.
set -euo pipefail

P=/proj
ROOT=$P/build/rootfs
OUT=$P/build/newlayer
LOGFILE=$P/build/layer.log

if ! command -v mksquashfs >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq squashfs-tools >/dev/null
fi

mkdir -p "$OUT"
rm -f "$OUT/minimal.squashfs" "$OUT/minimal.standard.squashfs" "$OUT/minimal.size" "$OUT/minimal.standard.size"

echo "[layer] compressing full rootfs -> casper/minimal.squashfs (xz)"
mksquashfs "$ROOT" "$OUT/minimal.squashfs" -comp xz -noappend -processors "$(nproc)" -xattrs-exclude '^trusted\.' > /tmp/mksquashfs.log 2>&1
grep -E 'Filesystem size|uncompressed filesystem size|Number of files|Number of directories' /tmp/mksquashfs.log | head -5 || true

BASE_SIZE=$(du -sb --apparent-size "$ROOT" | cut -f1)
echo -n "$BASE_SIZE" > "$OUT/minimal.size"

echo "[layer] creating empty casper/minimal.standard.squashfs"
rm -rf /tmp/emptylayer && mkdir -p /tmp/emptylayer
mksquashfs /tmp/emptylayer "$OUT/minimal.standard.squashfs" -comp xz -noappend >/dev/null 2>&1
STD_SIZE=$(du -sb --apparent-size /tmp/emptylayer | cut -f1)
echo -n "$STD_SIZE" > "$OUT/minimal.standard.size"

ls -la "$OUT"
echo "BASE_SIZE=$BASE_SIZE STD_SIZE=$STD_SIZE"
echo "LAYER_BUILD_DONE"
