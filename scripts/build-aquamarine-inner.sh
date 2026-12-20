#!/bin/bash
# Runs as root inside a Docker ubuntu:26.10 container (mounted at /proj).
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq \
  cmake ninja-build g++ pkg-config \
  libhyprutils-dev hyprwayland-scanner \
  libseat-dev libinput-dev libudev-dev \
  libwayland-dev libwayland-bin wayland-protocols \
  libpixman-1-dev libdrm-dev libgbm-dev \
  libegl-dev libgles-dev libgl-dev libopengl-dev \
  libdisplay-info-dev hwdata >/dev/null

rm -rf /tmp/aqua-src /tmp/aqua-build
cp -a /proj/src/aquamarine /tmp/aqua-src
cmake -GNinja -S /tmp/aqua-src -B /tmp/aqua-build \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=lib/x86_64-linux-gnu
cmake --build /tmp/aqua-build -j "$(nproc)"

ls -la /tmp/aqua-build/libaquamarine.so*
readelf -d /tmp/aqua-build/libaquamarine.so | grep -E 'SONAME' || true
cp -L /tmp/aqua-build/libaquamarine.so /proj/build/aquamarine/libaquamarine.so.0.14.0
strip --strip-unneeded /proj/build/aquamarine/libaquamarine.so.0.14.0
ls -la /proj/build/aquamarine/libaquamarine.so.0.14.0
echo AQUAMARINE_BUILD_DONE
