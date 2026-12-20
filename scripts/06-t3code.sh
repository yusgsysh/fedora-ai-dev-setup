#!/usr/bin/env bash
# Phase 6: install T3 Code headless CLI (official installer), set it up as a
# systemd user background service with lingering enabled, enable LAN pairing
# (T3 Connect disabled), and configure firewalld for port 3773 when active.
#
# Optional overrides:
#   T3_ENABLE_LAN=0                 Keep the service loopback-only; skip LAN setup/firewall.
#   T3_FIREWALL_SOURCE=10.0.0.0/24  Restrict 3773/tcp to this IPv4 source/CIDR via a rich rule
#                                   instead of allowing the port from any source.
set -euo pipefail

T3_VERSION="0.1.17"
export GOROOT=/usr/local/go
export GOPATH="$HOME/.go"
export GOPROXY="${GOPROXY:-https://proxy.golang.org,direct}"
for _d in "$GOPATH/bin" "/usr/local/go/bin" "$HOME/.bun/bin" "$HOME/.cargo/bin" "$HOME/.local/bin"; do
  case ":$PATH:" in
    *":$_d:"*) ;;
    *) PATH="$_d:$PATH" ;;
  esac
done
export PATH
unset _d
T3="$HOME/.local/bin/t3"

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

if [ -x "$T3" ]; then
  log "t3 CLI already installed at $T3"
else
  log "Installing T3 Code CLI v$T3_VERSION via official installer"
  T3CODE_VERSION="$T3_VERSION" curl -fsSL https://t3.codes/install.sh | sh
fi

[ -x "$T3" ] || die "t3 binary missing at $T3"
log "t3 --version: $("$T3" --version 2>&1 | head -1)"

# Install T3's built-in bash completion.
COMP_DIR="$HOME/.local/share/bash-completion/completions"
mkdir -p "$COMP_DIR"
if [ ! -s "$COMP_DIR/t3" ]; then
  TMP_COMP="$(mktemp)"
  if "$T3" --completions bash >"$TMP_COMP" 2>/dev/null && [ -s "$TMP_COMP" ]; then
    install -m 644 "$TMP_COMP" "$COMP_DIR/t3"
    log "Installed T3 bash completion: $COMP_DIR/t3"
  else
    log "WARNING: t3 --completions bash produced no output; continuing"
  fi
  rm -f "$TMP_COMP"
else
  log "T3 bash completion already present: $COMP_DIR/t3"
fi

# Enable lingering so systemd user services start at boot and survive logout.
USER_NAME="$(id -un)"
if [ "$(loginctl show-user "$USER_NAME" -p Linger --value 2>/dev/null || true)" != "yes" ]; then
  log "Enabling lingering for $USER_NAME"
  sudo -n loginctl enable-linger "$USER_NAME"
fi
log "Linger=$(loginctl show-user "$USER_NAME" -p Linger --value 2>/dev/null || echo unknown)"

UID_NUM="$(id -u)"
for _i in 1 2 3 4 5 6 7 8 9 10; do
  [ -S "/run/user/$UID_NUM/bus" ] && break
  sleep 1
done
[ -S "/run/user/$UID_NUM/bus" ] || die "systemd user bus not found at /run/user/$UID_NUM/bus"
export XDG_RUNTIME_DIR="/run/user/$UID_NUM"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"

# Make sure the user manager sees the same PATH/env before installing the unit.
systemctl --user set-environment \
  "PATH=$PATH" "GOROOT=$GOROOT" "GOPATH=$GOPATH" "GOPROXY=$GOPROXY"

log "Installing/repairing T3 Code systemd user background service"
"$T3" service install
log "Restarting T3 Code service so it picks up the updated environment"
"$T3" service restart

ENABLE_LAN="${T3_ENABLE_LAN:-1}"
FIREWALL_SOURCE="${T3_FIREWALL_SOURCE:-}"
T3_PORT="3773"

if [ "$ENABLE_LAN" = "1" ]; then
  log "Enabling T3 Code LAN pairing (T3 Connect disabled)"
  "$T3" up --lan --no-connect --yes

  if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld 2>/dev/null; then
    if [ -n "$FIREWALL_SOURCE" ]; then
      # Restrict T3 LAN access to a specific IPv4 source/CIDR instead of opening the port broadly.
      if sudo -n firewall-cmd --permanent --query-port="$T3_PORT/tcp" >/dev/null 2>&1; then
        log "Removing broad $T3_PORT/tcp port rule before applying source restriction"
        sudo -n firewall-cmd --permanent --remove-port="$T3_PORT/tcp" >/dev/null
      fi
      RICH_RULE="rule family=\"ipv4\" source address=\"$FIREWALL_SOURCE\" port port=\"$T3_PORT\" protocol=\"tcp\" accept"
      if sudo -n firewall-cmd --permanent --query-rich-rule="$RICH_RULE" >/dev/null 2>&1; then
        log "firewalld rich rule already present: $RICH_RULE"
      else
        log "Adding firewalld rich rule: $RICH_RULE"
        sudo -n firewall-cmd --permanent --add-rich-rule="$RICH_RULE" >/dev/null
      fi
    else
      if sudo -n firewall-cmd --permanent --query-port="$T3_PORT/tcp" >/dev/null 2>&1; then
        log "firewalld port $T3_PORT/tcp already allowed (any source)"
      else
        log "Allowing firewalld port $T3_PORT/tcp from any source"
        sudo -n firewall-cmd --permanent --add-port="$T3_PORT/tcp" >/dev/null
      fi
    fi
    sudo -n firewall-cmd --reload >/dev/null
    log "firewalld configured for T3 LAN access on port $T3_PORT/tcp"
  else
    log "WARNING: firewalld is not active; skipping firewall rule for $T3_PORT/tcp"
  fi
else
  log "T3 LAN mode disabled (T3_ENABLE_LAN=$ENABLE_LAN); existing firewall rules left unchanged"
fi

log "T3 service status"
"$T3" service status || die "t3 service status failed"

log "Phase 6 complete"
