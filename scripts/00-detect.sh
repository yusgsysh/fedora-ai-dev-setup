#!/usr/bin/env bash
# Phase 0: read-only system detection. Makes no changes.
set -u

echo "=== HOST ==="
hostname 2>/dev/null || true
hostname -I 2>/dev/null || true
uname -a
if [ -r /etc/os-release ]; then
  . /etc/os-release
  echo "PRETTY_NAME=${PRETTY_NAME:-unknown}"
  echo "VERSION_ID=${VERSION_ID:-unknown}"
fi
echo "ARCH=$(uname -m)"

echo "=== USER / SUDO ==="
whoami
echo "HOME=$HOME"
echo "SHELL=${SHELL:-unset}"
id
if sudo -n true 2>/dev/null; then echo "sudo_nopass=yes"; else echo "sudo_nopass=no"; fi

echo "=== SELINUX / FIREWALL ==="
if command -v getenforce >/dev/null 2>&1; then getenforce; else echo "getenforce unavailable"; fi
if command -v systemctl >/dev/null 2>&1; then
  echo "firewalld=$(systemctl is-active firewalld 2>/dev/null || true)"
  echo "default_target=$(systemctl get-default 2>/dev/null || true)"
fi

echo "=== PACKAGE MANAGER ==="
command -v dnf rpm || true
dnf --version 2>/dev/null | head -2 || true

echo "=== TOOLS ==="
for t in git git-lfs gh gcc g++ make cmake pkg-config go bun node npm claude magpie t3 t3code code zsh bash uv cargo cargo-binstall rg fd sd rtk curl wget jq python3; do
  p=$(command -v "$t" 2>/dev/null || true)
  if [ -n "$p" ]; then echo "$t: $p"; else echo "$t: MISSING"; fi
done

echo "=== DESKTOP ==="
echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-unset}"
echo "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset}"
echo "DISPLAY=${DISPLAY:-unset}"
echo "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-unset}"

echo "=== PATH / SHELL CONFIG ==="
echo "PATH=$PATH"
for f in "$HOME/.zshrc" "$HOME/.zshenv" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile"; do
  if [ -f "$f" ]; then echo "exists: $f"; else echo "absent: $f"; fi
done

echo "=== EXISTING AI/DEV CONFIG ==="
for d in "$HOME/.config/magpie" "$HOME/.claude" "$HOME/.t3" "$HOME/.config/t3" "$HOME/Applications" "$HOME/.local/bin"; do
  if [ -e "$d" ]; then echo "exists: $d"; else echo "absent: $d"; fi
done

echo "=== RESOURCES ==="
df -h / /home 2>/dev/null | tail -3 || true
free -h 2>/dev/null | head -2 || true
