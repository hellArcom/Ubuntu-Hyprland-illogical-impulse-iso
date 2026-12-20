#!/bin/bash
# Runs as root inside the Docker container (mounted at /proj).
# Builds build/rootfs from the Ubuntu 26.10 ISO layers and installs everything
# needed for Hyprland + Illogical Impulse.
set -euo pipefail

P=/proj
ROOT=$P/build/rootfs
LOG=$P/build/logs
mkdir -p "$LOG"

if ! command -v unsquashfs >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq squashfs-tools >/dev/null
fi

echo "[1/9] unsquash base layer (minimal.squashfs)"
rm -rf "$ROOT"
unsquashfs -no-progress -xattrs-exclude '^trusted\.' -d "$ROOT" "$P/build/iso-orig/casper/minimal.squashfs" > "$LOG/unsquash-base.log" 2>&1

echo "[2/9] overlay desktop layer (minimal.standard.squashfs)"
unsquashfs -no-progress -xattrs-exclude '^trusted\.' -f -d "$ROOT" "$P/build/iso-orig/casper/minimal.standard.squashfs" > "$LOG/unsquash-std.log" 2>&1

# Prepare chroot environment
mkdir -p "$ROOT/proc" "$ROOT/sys" "$ROOT/dev" "$ROOT/tmp" \
         "$ROOT/mnt/ii-src" "$ROOT/mnt/ii-scripts" "$ROOT/mnt/ii-assets"
mount -t proc proc "$ROOT/proc"
mount --bind /sys "$ROOT/sys"
mount --bind /dev "$ROOT/dev"
mount --bind "$P/src" "$ROOT/mnt/ii-src"
mount --bind "$P/scripts" "$ROOT/mnt/ii-scripts"
mount --bind "$P/build/assets" "$ROOT/mnt/ii-assets"

# DNS inside the chroot (the image uses a systemd-resolved symlink)
if [ -L "$ROOT/etc/resolv.conf" ]; then
  readlink "$ROOT/etc/resolv.conf" > /tmp/ii-resolv.link
elif [ -e "$ROOT/etc/resolv.conf" ]; then
  cp -a "$ROOT/etc/resolv.conf" /tmp/ii-resolv.orig
  readlink "$ROOT/etc/resolv.conf" > /tmp/ii-resolv.link 2>/dev/null || true
fi
rm -f "$ROOT/etc/resolv.conf"
cp /etc/resolv.conf "$ROOT/etc/resolv.conf"

run() {
  chroot "$ROOT" /usr/bin/env -i \
    HOME=/root TERM=dumb LANG=C.UTF-8 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    DEBIAN_FRONTEND=noninteractive \
    /bin/bash -c "$1"
}

if [ ! -f "$P/build/aquamarine/libaquamarine.so.0.14.0" ]; then
  echo "ERROR: build/aquamarine/libaquamarine.so.0.14.0 missing (run scripts/build-aquamarine.sh first)" >&2
  exit 1
fi

echo "[3/9] apt-get install packages"
# Keep the ISO apt source aside during the build: subiquity relies on
# /etc/apt/sources.list.d/cdrom.sources (with its inline one-time signing key)
# to install offline, so it must be present in the final rootfs.
run 'set -e
  if [ -f /etc/apt/sources.list.d/cdrom.sources ]; then
    mv /etc/apt/sources.list.d/cdrom.sources /tmp/cdrom.sources.keep
  fi
  apt-get update -qq
  grep -vE "^\s*(#|$)" /mnt/ii-scripts/packages.txt | xargs apt-get install -y --no-install-recommends
  apt-get clean
  rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb /var/cache/apt/archives/partial/*
  if [ -f /tmp/cdrom.sources.keep ]; then
    mv /tmp/cdrom.sources.keep /etc/apt/sources.list.d/cdrom.sources
  fi' > "$LOG/apt.log" 2>&1

echo "[4/9] fonts, themes, cursors, helper binaries"
run 'bash /mnt/ii-scripts/install-assets.sh' > "$LOG/assets.log" 2>&1

echo "[5/9] build and install Quickshell 0.3.2 (pinned commit 4f508be)"
run 'set -e
  export PKG_CONFIG_PATH=/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/share/pkgconfig
  rm -rf /tmp/qs-build
  cmake -GNinja -S /mnt/ii-src/quickshell -B /tmp/qs-build \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DDISTRIBUTOR="Ubuntu II Remix" \
    -DINSTALL_QML_PREFIX=lib/x86_64-linux-gnu/qt6/qml
  cmake --build /tmp/qs-build -j "$(nproc)"
  DESTDIR=/ cmake --install /tmp/qs-build
  rm -rf /tmp/qs-build' > "$LOG/qs.log" 2>&1

echo "[5b/9] install patched aquamarine (VirtualBox software-rendering fix)"
if [ ! -f "$P/build/aquamarine/libaquamarine.so.0.14.0" ]; then
  echo "ERROR: build/aquamarine/libaquamarine.so.0.14.0 missing (run scripts/build-aquamarine.sh first)" >&2
  exit 1
fi
patched=0
for lib in "$ROOT"/usr/lib/*/libaquamarine.so.0.14.0; do
  [ -e "$lib" ] || continue
  cp -f "$P/build/aquamarine/libaquamarine.so.0.14.0" "$lib"
  chown 0:0 "$lib"
  chmod 0644 "$lib"
  echo "patched $lib"
  patched=$((patched + 1))
done
if [ "$patched" -eq 0 ]; then
  echo "ERROR: no libaquamarine.so.0.14.0 found in rootfs (package version changed?)" >&2
  exit 1
fi

echo "[6/9] Python virtualenv (uv, Python 3.12)"
run 'set -e
  export UV_PYTHON_INSTALL_DIR=/opt/uv-python UV_CACHE_DIR=/tmp/uv-cache UV_LINK_MODE=copy
  mkdir -p /opt/uv-python
  rm -rf /opt/illogical-impulse-venv
  uv venv --prompt .venv /opt/illogical-impulse-venv -p 3.12
  VIRTUAL_ENV=/opt/illogical-impulse-venv uv pip install -r /mnt/ii-src/dots-hyprland/sdata/uv/requirements.txt
  /opt/illogical-impulse-venv/bin/python -c "import gi, cairo, pywayland, cv2, numpy, dbus, materialyoucolor, sass; print(\"PY_IMPORTS_OK\")"
  chmod -R a+rX /opt/illogical-impulse-venv /opt/uv-python
  rm -rf /tmp/uv-cache /root/.cache /root/.local/share/uv' > "$LOG/uv.log" 2>&1

echo "[7/9] system configuration"
run 'bash /mnt/ii-scripts/configure-system.sh' > "$LOG/system.log" 2>&1

echo "[8/9] illogical-impulse dotfiles"
run 'bash /mnt/ii-scripts/install-dotfiles.sh' > "$LOG/dotfiles.log" 2>&1

echo "[9/9] cleanup"
rm -rf "$ROOT/opt/dots-hyprland/cache" "$ROOT/home/ubuntu/.cache"
rm -rf "$ROOT/tmp/"* "$ROOT/root/.cache" 2>/dev/null || true
chmod 1777 "$ROOT/tmp"

# Restore /etc/resolv.conf as it was in the image
umount "$ROOT/mnt/ii-src" "$ROOT/mnt/ii-scripts" "$ROOT/mnt/ii-assets"
rmdir "$ROOT/mnt/ii-src" "$ROOT/mnt/ii-scripts" "$ROOT/mnt/ii-assets" 2>/dev/null || true
rm -f "$ROOT/etc/resolv.conf"
if [ -s /tmp/ii-resolv.link ]; then
  ln -s "$(cat /tmp/ii-resolv.link)" "$ROOT/etc/resolv.conf"
elif [ -f /tmp/ii-resolv.orig ]; then
  cp -a /tmp/ii-resolv.orig "$ROOT/etc/resolv.conf"
fi

du -sh "$ROOT"
echo "ROOTFS_BUILD_DONE"
