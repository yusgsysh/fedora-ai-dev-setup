#!/usr/bin/env bash
# Phase 6: install T3 Code headless CLI (official installer) and set it up as a
# systemd user background service with lingering enabled.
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

log "T3 service status"
"$T3" service status || die "t3 service status failed"

log "Phase 6 complete"
