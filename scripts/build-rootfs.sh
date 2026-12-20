#!/usr/bin/env bash
# Build build/rootfs (Ubuntu 26.10 + Hyprland + Illogical Impulse) inside a
# privileged Docker container. Nothing on the host system is modified.
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

"$PROJ/scripts/build-aquamarine.sh"

docker run --rm --privileged --network host \
  -v "$PROJ:/proj" \
  ubuntu:26.10 bash /proj/scripts/rootfs-build-inner.sh
