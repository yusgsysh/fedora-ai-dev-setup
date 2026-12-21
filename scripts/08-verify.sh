#!/usr/bin/env bash
# Phase 8: final verification. Run as a fresh login shell on the target host.
set -u

echo "=== SYSTEM ==="
hostname
hostname -I 2>/dev/null || true
. /etc/os-release
echo "$PRETTY_NAME ($(uname -m), kernel $(uname -r))"
echo "user=$(id -un) HOME=$HOME SHELL=${SHELL:-unset} Linger=$(loginctl show-user "$(id -un)" -p Linger --value 2>/dev/null || echo unknown)"
echo "SELinux=$(getenforce 2>/dev/null || echo unknown) firewalld=$(systemctl is-active firewalld 2>/dev/null || echo unknown)"
echo "default_target=$(systemctl get-default 2>/dev/null || echo unknown)"

echo "=== PATH ==="
echo "PATH=$PATH"
dups="$(printf '%s\n' "$PATH" | tr ':' '\n' | sort | uniq -d)"
if [ -z "$dups" ]; then echo "PATH duplicates: none"; else echo "PATH duplicates: $dups"; fi

echo "=== COMMAND RESOLUTION (fresh login shell) ==="
for c in go bun claude magpie t3 git git-lfs gh gcc g++ make cmake pkg-config uv uvx rg fd sd rtk; do
  p=$(command -v "$c" 2>/dev/null || true)
  if [ -n "$p" ]; then echo "$c -> $p"; else echo "$c -> MISSING"; fi
done

echo "=== GO ==="
go version
go env GOROOT GOPATH GOPROXY GOVERSION

echo "=== BUN ==="
bun --version
bun --revision
if bun pm --help >/dev/null 2>&1; then echo "bun pm --help: OK"; else echo "bun pm --help: FAILED"; fi

echo "=== CLAUDE CODE ==="
claude --version

echo "=== MAGPIE ==="
DO_NOT_TRACK=1 magpie --version
if DO_NOT_TRACK=1 magpie --help >/dev/null 2>&1; then echo "magpie --help: OK"; else echo "magpie --help: FAILED"; fi
if pgrep -x magpie >/dev/null 2>&1; then echo "magpie processes: RUNNING"; else echo "magpie processes: none"; fi
echo "systemd magpie.service active=$(systemctl --user is-active magpie.service 2>/dev/null || true) enabled=$(systemctl --user is-enabled magpie.service 2>/dev/null || true)"
DO_NOT_TRACK=1 magpie daemon status || true
if ss -ltn 2>/dev/null | rg -q ':3425'; then ss -ltn 2>/dev/null | rg ':3425'; else echo "port 3425: NOT LISTENING"; fi

echo "=== GIT / DEV TOOLCHAIN ==="
git --version
git lfs version
gh --version | head -1
gcc --version | head -1
g++ --version | head -1
make --version | head -1
cmake --version | head -1
pkg-config --version
uv --version
rg --version | head -2
fd --version
sd --version
rtk --version
if rtk --help >/dev/null 2>&1; then echo "rtk --help: OK"; else echo "rtk --help: FAILED"; fi
rpm -q openssl-devel sqlite-devel zlib-ng-compat-devel 7zip git-lfs
for f in /usr/include/openssl/ssl.h /usr/include/sqlite3.h /usr/include/zlib.h; do
  [ -f "$f" ] && echo "header OK: $f" || echo "header MISSING: $f"
done

echo "=== T3 CODE (headless) ==="
t3 --version
t3 service status || true
echo "systemd t3code.service active=$(systemctl --user is-active t3code.service 2>/dev/null || true) enabled=$(systemctl --user is-enabled t3code.service 2>/dev/null || true)"
t3 status || true
if ss -ltn 2>/dev/null | rg -q ':3773'; then ss -ltn 2>/dev/null | rg ':3773'; else echo "port 3773: NOT LISTENING"; fi
if command -v firewall-cmd >/dev/null 2>&1; then
  FW_CMD=()
  if sudo -n firewall-cmd --state >/dev/null 2>&1; then
    FW_CMD=(sudo -n firewall-cmd)
  elif firewall-cmd --state >/dev/null 2>&1; then
    FW_CMD=(firewall-cmd)
  fi
  if [ "${#FW_CMD[@]}" -gt 0 ]; then
    echo "firewalld ports: $("${FW_CMD[@]}" --list-ports 2>/dev/null || true)"
    echo "firewalld rich rules: $("${FW_CMD[@]}" --list-rich-rules 2>/dev/null || true)"
    if "${FW_CMD[@]}" --query-port=3773/tcp >/dev/null 2>&1; then
      echo "firewalld 3773/tcp: ALLOWED (any source)"
    elif "${FW_CMD[@]}" --list-rich-rules 2>/dev/null | rg -q 'port="3773".*protocol="tcp"'; then
      echo "firewalld 3773/tcp: ALLOWED (source-restricted rich rule)"
    else
      echo "firewalld 3773/tcp: not allowed (LAN pairing may be unreachable)"
    fi
  fi
fi
MAIN_PID="$(systemctl --user show -p MainPID --value t3code.service 2>/dev/null || true)"
if [ -n "${MAIN_PID:-}" ] && [ "$MAIN_PID" != "0" ] && [ -r "/proc/$MAIN_PID/environ" ]; then
  echo "service PATH=$(tr '\0' '\n' < "/proc/$MAIN_PID/environ" | rg '^PATH=' || true)"
fi

echo "=== BASH COMPLETIONS (interactive shell) ==="
bash -ic 'type _magpie >/dev/null 2>&1 && echo "magpie completion function: loaded" || echo "magpie completion function: NOT loaded"; complete -p magpie 2>&1 || true; complete -p t3 2>&1 || true' 2>/dev/null || true

echo "=== SHELL CONFIG ==="
ls -la "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.config/environment.d/90-fedora-ai-dev.conf" "$HOME/.config/fedora-ai-setup/bashrc-managed-block.sh" 2>&1
echo "backup_dir=$(cat "$HOME/.config/fedora-ai-setup/latest-backup-path" 2>/dev/null || echo unknown)"

echo "=== RESOURCES ==="
df -h / | tail -1
free -h | head -2
