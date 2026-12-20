#!/usr/bin/env bash
# Pack build/rootfs into the new squashfs layers (build/newlayer/) inside Docker.
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

docker run --rm --privileged \
  -v "$PROJ:/proj" \
  ubuntu:26.10 bash /proj/scripts/build-layer-inner.sh
