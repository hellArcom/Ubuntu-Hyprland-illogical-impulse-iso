#!/bin/bash
# Runs as root inside the chroot (build/rootfs).
# Installs the illogical-impulse dotfiles (end-4/dots-hyprland) for the live user "ubuntu"
# and puts a copy in /etc/skel so every newly created user gets the same desktop.
set -euo pipefail

echo "[dotfiles] temporary ubuntu user (uid 1000)"
cp -a /etc/passwd /tmp/ii-passwd.bak
cp -a /etc/group /tmp/ii-group.bak
cp -a /etc/shadow /tmp/ii-shadow.bak
cp -a /etc/gshadow /tmp/ii-gshadow.bak
echo 'ubuntu:x:1000:1000:Ubuntu:/home/ubuntu:/bin/bash' >> /etc/passwd
echo 'ubuntu:x:1000:' >> /etc/group
echo 'ubuntu:!:20000:0:99999:7:::' >> /etc/shadow
echo 'ubuntu:!::' >> /etc/gshadow
echo 'ubuntu ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/99-ii-build
chmod 440 /etc/sudoers.d/99-ii-build

mkdir -p /home/ubuntu /tmp/runtime-ubuntu
cp -a /etc/skel/. /home/ubuntu/
chown 1000:1000 /home/ubuntu /tmp/runtime-ubuntu
chmod 700 /tmp/runtime-ubuntu

echo "[dotfiles] copy dots-hyprland"
rm -rf /opt/dots-hyprland
cp -a /mnt/ii-src/dots-hyprland /opt/dots-hyprland
chmod -R a+rX /opt/dots-hyprland

echo "[dotfiles] run ./setup install --skip-alldeps --skip-allsetups --skip-backup --force"
chroot --userspec=1000:1000 / /usr/bin/env -i \
  HOME=/home/ubuntu USER=ubuntu LOGNAME=ubuntu LANG=C.UTF-8 \
  XDG_RUNTIME_DIR=/tmp/runtime-ubuntu \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  bash -c 'cd /opt/dots-hyprland && ./setup install --skip-alldeps --skip-allsetups --skip-backup --force'

echo "[dotfiles] Qt 6.11 compatibility: drop FluentWinUI3 import (style not shipped by Ubuntu's Qt)"
find /home/ubuntu/.config/quickshell/ii -name 'WTextField.qml' -exec sed -i '/^import QtQuick.Controls.FluentWinUI3$/d' {} +

echo "[dotfiles] shared python venv symlink"
mkdir -p /home/ubuntu/.local/state/quickshell
ln -sfn /opt/illogical-impulse-venv /home/ubuntu/.local/state/quickshell/.venv

echo "[dotfiles] French AZERTY keyboard layout for Hyprland"
cat > /home/ubuntu/.config/hypr/custom/general.lua <<'EOF'
-- Ubuntu II Remix: French AZERTY keyboard layout, no Hyprland update popup
hl.config({
    input = {
        kb_layout = "fr",
    },
    ecosystem = {
        no_update_news = true,
    },
})
EOF

chown -R 1000:1000 /home/ubuntu

echo "[dotfiles] populate /etc/skel"
rsync -a --exclude='.cache' /home/ubuntu/ /etc/skel/
find /etc/skel/.config/quickshell/ii -name 'WTextField.qml' -exec sed -i '/^import QtQuick.Controls.FluentWinUI3$/d' {} +
mkdir -p /etc/skel/.local/state/quickshell
ln -sfn /opt/illogical-impulse-venv /etc/skel/.local/state/quickshell/.venv
chown -R root:root /etc/skel

echo "[dotfiles] restore account databases"
cp -a /tmp/ii-passwd.bak /etc/passwd
cp -a /tmp/ii-group.bak /etc/group
cp -a /tmp/ii-shadow.bak /etc/shadow
cp -a /tmp/ii-gshadow.bak /etc/gshadow
rm -f /tmp/ii-passwd.bak /tmp/ii-group.bak /tmp/ii-shadow.bak /tmp/ii-gshadow.bak /etc/sudoers.d/99-ii-build
rmdir /tmp/runtime-ubuntu 2>/dev/null || true

echo "[dotfiles] done"
