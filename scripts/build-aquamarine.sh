#!/usr/bin/env bash
# Build the patched aquamarine 0.14.0 library inside a Docker ubuntu:26.10
# container (host system untouched). Output:
#   build/aquamarine/libaquamarine.so.0.14.0
# The patch stops aquamarine from retrying renderer creation on every commit
# when the primary GPU has no matching EGL device (software rendering in
# VirtualBox/VMware). See https://github.com/hyprwm/aquamarine/issues/425.
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$PROJ/build/aquamarine"

docker run --rm -v "$PROJ:/proj" ubuntu:26.10 bash /proj/scripts/build-aquamarine-inner.sh
