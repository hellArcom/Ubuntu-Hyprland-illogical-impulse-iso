#!/usr/bin/env bash
# Run a command (or a script on stdin) inside build/rootfs.
# Uses a privileged Docker container so the host system is never modified
# and host root privileges are not needed.
#
# Usage:
#   scripts/chroot.sh apt-get update
#   scripts/chroot.sh <<'EOF'
#   ...shell script...
#   EOF
#
# The project src/ and scripts/ folders are mounted at /src and /scripts (read-only)
# inside the chroot for convenience.
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT="$PROJ/build/rootfs"

if [ "$#" -gt 0 ]; then
  CMD="$(printf '%q ' "$@")"
else
  CMD="$(cat)"
fi

export II_CMD="$CMD"

exec docker run --rm --privileged --network host \
  -e II_CMD \
  -v "$ROOT:/rootfs" \
  -v "$PROJ/src:/src:ro" \
  -v "$PROJ/scripts:/scripts:ro" \
  -v "$PROJ/build/assets:/assets:ro" \
  ubuntu:26.10 bash -c '
    set -e
    mkdir -p /rootfs/proc /rootfs/sys /rootfs/dev /rootfs/tmp
    mount -t proc proc /rootfs/proc
    mount --bind /sys /rootfs/sys
    mount --bind /dev /rootfs/dev
    mkdir -p /rootfs/mnt/ii-src /rootfs/mnt/ii-scripts /rootfs/mnt/ii-assets
    mount --bind /src /rootfs/mnt/ii-src
    mount --bind /scripts /rootfs/mnt/ii-scripts
    mount --bind /assets /rootfs/mnt/ii-assets
    if [ -e /rootfs/etc/resolv.conf ] && [ ! -f /rootfs/etc/resolv.conf.ii-orig ] && [ ! -L /rootfs/etc/resolv.conf.ii-orig ]; then
      cp -a /rootfs/etc/resolv.conf /rootfs/etc/resolv.conf.ii-orig
    fi
    rm -f /rootfs/etc/resolv.conf
    cp /etc/resolv.conf /rootfs/etc/resolv.conf
    exec chroot /rootfs /usr/bin/env -i \
      HOME=/root TERM=xterm LANG=C.UTF-8 \
      PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
      DEBIAN_FRONTEND=noninteractive \
      /bin/bash -c "$II_CMD"
  '
