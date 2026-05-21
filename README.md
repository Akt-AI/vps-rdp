# VPS Remote Desktop Setup

This repository contains two setup scripts for Ubuntu VPS instances:

- `scripts/setup-vnc.sh` - TigerVNC + Xfce
- `scripts/setup-rdp.sh` - xrdp + Xfce

## Layout

```text
vps-remote-desktop/
├── README.md
└── scripts/
    ├── setup-vnc.sh
    └── setup-rdp.sh
```

## VNC

The VNC script supports two common deployment modes:

- `MODE=localhost` for SSH-tunnel-only access
- `MODE=lan` for direct `vnc://IP:5901` access from macOS Screen Sharing

Example:

```bash
sudo USERNAME=ed MODE=lan ./scripts/setup-vnc.sh
```

Common options:

- `USERNAME=ed` target user account
- `DISPLAY_NUM=1` VNC display
- `GEOMETRY=1440x900` desktop size
- `PASSWORD_MODE=prompt|generate|file`
- `ENABLE_LINGER=1` keep the user service available after logout

## RDP

The RDP script installs `xrdp`, configures Xfce, and opens port `3389` when `ufw` is present.

Example:

```bash
sudo ./scripts/setup-rdp.sh
```

After setup, connect with an RDP client to:

```text
<server-ip>:3389
```

Login with the Ubuntu username and password.

## Notes

- Run both scripts with `sudo`.
- On public VPS instances, prefer VNC over SSH tunnel mode unless you explicitly want LAN-exposed access.
- If you expose either service directly, add firewall rules carefully.
