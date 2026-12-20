#!/bin/bash
# Runs as root inside the chroot (build/rootfs).
# System-wide configuration for the Ubuntu + Hyprland + Illogical Impulse remix.
set -euo pipefail

echo "[system] French locale"
sed -i 's/^# *fr_FR.UTF-8 UTF-8/fr_FR.UTF-8 UTF-8/' /etc/locale.gen 2>/dev/null || true
grep -q '^fr_FR.UTF-8 UTF-8' /etc/locale.gen 2>/dev/null || echo 'fr_FR.UTF-8 UTF-8' >> /etc/locale.gen
locale-gen fr_FR.UTF-8 >/dev/null
printf 'LANG="fr_FR.UTF-8"\nLANGUAGE="fr_FR:fr"\n' > /etc/default/locale

echo "[system] French AZERTY keyboard (X11/GDM/Xwayland)"
cat > /etc/default/keyboard <<'EOF'
# KEYBOARD CONFIGURATION FILE

# Consult the keyboard(5) manual page.

XKBMODEL="pc105"
XKBLAYOUT="fr"
XKBVARIANT=""
XKBOPTIONS=""

BACKSPACE="guess"
EOF

echo "[system] timezone Europe/Paris"
ln -sfn /usr/share/zoneinfo/Europe/Paris /etc/localtime
echo 'Europe/Paris' > /etc/timezone

echo "[system] GDM automatic login"
python3 - <<'PY'
import re
p = '/etc/gdm3/custom.conf'
s = open(p).read()
if 'AutomaticLoginEnable' in s:
    s = re.sub(r'^#?\s*AutomaticLoginEnable\s*=.*$', 'AutomaticLoginEnable = true', s, flags=re.M)
else:
    s = s.replace('[daemon]\n', '[daemon]\nAutomaticLoginEnable = true\n', 1)
if 'AutomaticLogin =' in s:
    s = re.sub(r'^#?\s*AutomaticLogin\s*=.*$', 'AutomaticLogin = ubuntu', s, flags=re.M)
else:
    s = s.replace('AutomaticLoginEnable = true\n', 'AutomaticLoginEnable = true\nAutomaticLogin = ubuntu\n', 1)
open(p, 'w').write(s)
PY
grep -v '^#' /etc/gdm3/custom.conf | grep -v '^$'

echo "[system] quit plymouth before GDM starts (GDM 51 autologin fallback bug)"
# gdm3 51 arms a 10 s deferred `plymouth quit` when the autologin session registers
# while plymouth is still running. The resulting VT change makes GDM spawn a greeter
# on tty1 over the user session (GNOME/gdm#1106, LP #2162542), so VirtualBox ends up
# showing the login screen. Quit plymouth before GDM starts: GDM then sees plymouth
# as stopped and never arms the fallback.
mkdir -p /etc/systemd/system/gdm.service.d
cat > /etc/systemd/system/gdm.service.d/10-plymouth-quit.conf <<'EOF'
[Service]
ExecStartPre=-/usr/bin/plymouth quit
ExecStartPre=-/usr/bin/plymouth --wait
EOF

echo "[system] Hyprland session wrapper (software rendering in VirtualBox/VMware)"
# VirtualBox/VMware use the vmwgfx driver (VMSVGA): without 3D acceleration EGL
# cannot initialize, and with 3D acceleration dmabuf sharing is broken. Hyprland
# then crashes and GDM falls back to the login screen. Force Mesa's software
# drivers for these guests so autologin lands on the Hyprland + II desktop.
cat > /usr/local/bin/hyprland-session <<'EOF'
#!/bin/sh
# Ubuntu Hyprland + Illogical Impulse session launcher.
case "$(systemd-detect-virt -v 2>/dev/null)" in
    oracle|vmware)
        export MESA_LOADER_DRIVER_OVERRIDE=kms_swrast
        export LIBGL_ALWAYS_SOFTWARE=1
        ;;
esac
exec /usr/bin/start-hyprland "$@"
EOF
chmod 0755 /usr/local/bin/hyprland-session
if [ -f /usr/share/wayland-sessions/hyprland.desktop ]; then
  sed -i 's|^Exec=.*|Exec=/usr/local/bin/hyprland-session|' /usr/share/wayland-sessions/hyprland.desktop
  grep '^Exec=' /usr/share/wayland-sessions/hyprland.desktop
fi

echo "[system] default session for user ubuntu -> Hyprland (AccountsService)"
mkdir -p /var/lib/AccountsService/users /var/lib/AccountsService/icons
cat > /var/lib/AccountsService/users/ubuntu <<'EOF'
[User]
Session=hyprland
XSession=hyprland
SystemAccount=false
EOF
chmod 600 /var/lib/AccountsService/users/ubuntu
chown root:root /var/lib/AccountsService/users/ubuntu

echo "[system] udev / modules for ydotool, ddcutil, backlight"
cat > /etc/udev/rules.d/99-illogical-impulse.rules <<'EOF'
# Allow any local user to use the virtual keyboard (ydotool) without extra group setup
KERNEL=="uinput", MODE="0666"
# Allow ddcutil to access monitors without adding users to the i2c group
SUBSYSTEM=="i2c-dev", MODE="0666"
# Allow brightnessctl to change the backlight without adding users to the video group
SUBSYSTEM=="backlight", RUN+="/bin/chmod 0666 /sys/class/backlight/%k/brightness"
EOF
echo 'i2c-dev' > /etc/modules-load.d/i2c-dev.conf

echo "[system] enable bluetooth service"
systemctl enable bluetooth >/dev/null 2>&1 || ln -sfn /usr/lib/systemd/system/bluetooth.service /etc/systemd/system/dbus-org.bluez.service
ls -la /etc/systemd/system/multi-user.target.wants/ | grep -i bluetooth || true

echo "[system] done"
