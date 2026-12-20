#!/usr/bin/env bash
# Boot the built ISO in a headless QEMU/KVM VM (BIOS or UEFI).
# Usage: qemu-test.sh [ISO] [bios|uefi] [state-dir]
# Control with scripts/qemu-ctl.py <state-dir>/qmp.sock ...
set -euo pipefail

PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:-$PROJ/ubuntu-26.10-hyprland-ii-amd64.iso}"
MODE="${2:-bios}"
STATE="${3:-/tmp/ii-qemu-$MODE}"
mkdir -p "$STATE"
rm -f "$STATE/qmp.sock" "$STATE/serial.sock" "$STATE/serial.log"

COMMON=(
  -enable-kvm -cpu host -smp 4 -m 6144 -machine q35
  -device virtio-vga -display none -no-reboot
  -device virtio-rng-pci
  -device qemu-xhci -device usb-tablet
  -nic user,model=virtio-net-pci
)
EXTRA=()
if [ -n "${EXTRA_DISK:-}" ]; then
  EXTRA+=(-drive file="$EXTRA_DISK",if=virtio,format=qcow2,cache=writeback)
fi
if [ "$MODE" = "uefi" ]; then
  cp -f /usr/share/OVMF/OVMF_VARS_4M.fd "$STATE/OVMF_VARS.fd"
  EXTRA=(
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
    -drive if=pflash,format=raw,file="$STATE/OVMF_VARS.fd"
  )
fi

exec qemu-system-x86_64 "${COMMON[@]}" "${EXTRA[@]}" \
  -drive file="$ISO",media=cdrom,readonly=on \
  -qmp unix:"$STATE/qmp.sock",server,nowait \
  -chardev socket,id=ser0,path="$STATE/serial.sock",server=on,wait=off,logfile="$STATE/serial.log" \
  -serial chardev:ser0 \
  -pidfile "$STATE/qemu.pid"
