#!/usr/bin/env bash
set -euo pipefail

USERNAME="${SUDO_USER:-$USER}"
DISPLAY_NUM="${DISPLAY_NUM:-1}"
GEOMETRY="${GEOMETRY:-1440x900}"
MODE="${MODE:-localhost}"
PASSWORD_MODE="${PASSWORD_MODE:-prompt}"
PASSWORD_FILE="${PASSWORD_FILE:-}"
ENABLE_LINGER="${ENABLE_LINGER:-0}"

usage() {
  cat <<'EOT'
Usage:
  sudo ./setup-vnc.sh [options]

Environment variables:
  USERNAME=ed            Target user account. Defaults to the sudo caller.
  DISPLAY_NUM=1          VNC display number. Defaults to 1.
  GEOMETRY=1440x900      Desktop size.
  MODE=localhost|lan     localhost = SSH tunnel only, lan = direct vnc://IP:5901.
  PASSWORD_MODE=prompt|generate|file
  PASSWORD_FILE=/path    File containing the VNC password when PASSWORD_MODE=file.
  ENABLE_LINGER=1        Keep the user service available after logout.

Examples:
  sudo USERNAME=ed MODE=lan ./setup-vnc.sh
  sudo USERNAME=ed MODE=localhost PASSWORD_MODE=prompt ./setup-vnc.sh
  sudo USERNAME=ed PASSWORD_MODE=file PASSWORD_FILE=$HOME/vnc-pass ./setup-vnc.sh
EOT
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo: sudo $0" >&2
  exit 1
fi

if [[ "$MODE" != "localhost" && "$MODE" != "lan" ]]; then
  echo "MODE must be localhost or lan" >&2
  exit 1
fi

if [[ "$PASSWORD_MODE" != "prompt" && "$PASSWORD_MODE" != "generate" && "$PASSWORD_MODE" != "file" ]]; then
  echo "PASSWORD_MODE must be prompt, generate, or file" >&2
  exit 1
fi

HOME_DIR="$(getent passwd "$USERNAME" | cut -d: -f6)"
if [[ -z "${HOME_DIR:-}" || ! -d "$HOME_DIR" ]]; then
  echo "Could not determine home directory for user: $USERNAME" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
echo "Installing packages..."
apt-get update
apt-get install -y xfce4 xfce4-goodies tigervnc-standalone-server tigervnc-common dbus-x11

install -d -o "$USERNAME" -g "$USERNAME" -m 700 "$HOME_DIR/.vnc"
install -d -o "$USERNAME" -g "$USERNAME" -m 700 "$HOME_DIR/.config/systemd/user"

cat >"$HOME_DIR/.vnc/xstartup" <<'EOT'
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
exec startxfce4
EOT
chown "$USERNAME:$USERNAME" "$HOME_DIR/.vnc/xstartup"
chmod 700 "$HOME_DIR/.vnc/xstartup"

PASSFILE="$(mktemp)"
trap 'rm -f "$PASSFILE"' EXIT

case "$PASSWORD_MODE" in
  prompt)
    echo "Set the VNC password now."
    su - "$USERNAME" -c "vncpasswd"
    ;;
  generate)
    VNC_PASSWORD="$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 16)"
    if [[ -z "${VNC_PASSWORD}" ]]; then
      echo "Failed to generate a VNC password." >&2
      exit 1
    fi
    printf '%s\n%s\nn\n' "$VNC_PASSWORD" "$VNC_PASSWORD" | vncpasswd "$PASSFILE"
    install -o "$USERNAME" -g "$USERNAME" -m 600 "$PASSFILE" "$HOME_DIR/.vnc/passwd"
    ;;
  file)
    if [[ -z "${PASSWORD_FILE}" || ! -f "${PASSWORD_FILE}" ]]; then
      echo "PASSWORD_FILE must point to an existing file." >&2
      exit 1
    fi
    install -o "$USERNAME" -g "$USERNAME" -m 600 "$PASSWORD_FILE" "$HOME_DIR/.vnc/passwd"
    ;;
esac

if [[ "$MODE" == "localhost" ]]; then
  LOCALHOST_FLAG="yes"
else
  LOCALHOST_FLAG="no"
fi

SERVICE_FILE="$HOME_DIR/.config/systemd/user/vncserver@.service"
cat >"$SERVICE_FILE" <<EOF2
[Unit]
Description=TigerVNC server on display %i
After=network.target

[Service]
Type=simple
ExecStartPre=-/usr/bin/vncserver -kill :%i
ExecStart=/usr/bin/vncserver :%i -geometry $GEOMETRY -localhost $LOCALHOST_FLAG -fg
ExecStop=/usr/bin/vncserver -kill :%i
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
EOF2
chown "$USERNAME:$USERNAME" "$SERVICE_FILE"

echo "Reloading user systemd..."
runuser -u "$USERNAME" -- systemctl --user daemon-reload

if [[ "$ENABLE_LINGER" == "1" ]]; then
  loginctl enable-linger "$USERNAME"
fi

echo "Enabling and starting the VNC service..."
runuser -u "$USERNAME" -- systemctl --user enable --now "vncserver@${DISPLAY_NUM}.service"

cat <<EOF3

Done.

Mode:
  $MODE

Display:
  :$DISPLAY_NUM

Connect:
EOF3

if [[ "$MODE" == "localhost" ]]; then
  cat <<EOF4
  ssh -L 590${DISPLAY_NUM}:localhost:590${DISPLAY_NUM} ${USERNAME}@YOUR_VPS_IP
  vnc://localhost:590${DISPLAY_NUM}
EOF4
else
  cat <<EOF4
  vnc://YOUR_VPS_IP:590${DISPLAY_NUM}
EOF4
fi

if [[ "$PASSWORD_MODE" == "generate" ]]; then
  echo
  echo "Generated VNC password:"
  echo "  $VNC_PASSWORD"
fi
