#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run this script with sudo:" >&2
  echo "  sudo $0" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y xfce4 xfce4-goodies xrdp dbus-x11

if getent group ssl-cert >/dev/null; then
  usermod -aG ssl-cert xrdp || true
fi

cat >/etc/xrdp/startwm.sh <<'EOF'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS
unset XDG_RUNTIME_DIR
exec startxfce4
EOF
chmod +x /etc/xrdp/startwm.sh

systemctl enable xrdp
systemctl restart xrdp

if command -v ufw >/dev/null 2>&1; then
  ufw allow 3389/tcp || true
fi

cat <<'EOF'
XFCE and xrdp are installed.

Connect with an RDP client to:
  <server-ip>:3389

Login with your Ubuntu username and password.
EOF
