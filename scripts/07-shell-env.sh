#!/usr/bin/env bash
# Phase 7 (run before T3 service install): configure idempotent shell PATH/env,
# environment.d for systemd user services, and reload user manager environment.
set -euo pipefail

BASE_DIR="$HOME/.config/fedora-ai-setup"
mkdir -p "$BASE_DIR"

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }

# ---- Managed block in ~/.bashrc -------------------------------------------
BLOCK_FILE="$(mktemp)"
trap 'rm -f "$BLOCK_FILE"' EXIT
cat > "$BLOCK_FILE" <<'BLOCK'
# >>> fedora-ai-dev-setup >>>
# Managed by fedora-ai-dev-setup scripts; do not edit this block by hand.
export BUN_INSTALL="$HOME/.bun"
export GOROOT=/usr/local/go
export GOPATH="$HOME/.go"
export GOPROXY="${GOPROXY:-https://proxy.golang.org,direct}"
for _ai_dev_dir in "$GOPATH/bin" "/usr/local/go/bin" "$HOME/.bun/bin" "$HOME/.cargo/bin" "$HOME/.local/bin"; do
  case ":$PATH:" in
    *":$_ai_dev_dir:"*) ;;
    *) PATH="$_ai_dev_dir:$PATH" ;;
  esac
done
export PATH
unset _ai_dev_dir
case "$-" in
  *i*)
    for _ai_dev_comp in "$HOME/.local/share/bash-completion/completions/magpie" "$HOME/.local/share/bash-completion/completions/t3"; do
      if [ -r "$_ai_dev_comp" ]; then . "$_ai_dev_comp"; fi
    done
    unset _ai_dev_comp
    ;;
esac
# <<< fedora-ai-dev-setup <<<
BLOCK
cp "$BLOCK_FILE" "$BASE_DIR/bashrc-managed-block.sh"

CURRENT_RC="$(mktemp)"
if [ -f "$HOME/.bashrc" ]; then
  cp -a "$HOME/.bashrc" "$CURRENT_RC"
else
  : > "$CURRENT_RC"
fi

# Strip any previous managed block, then append the current one.
FILTERED="$(mktemp)"
awk -v s='# >>> fedora-ai-dev-setup >>>' -v e='# <<< fedora-ai-dev-setup <<<' '
  $0 == s { skip = 1; next }
  $0 == e { skip = 0; next }
  !skip { print }
' "$CURRENT_RC" > "$FILTERED"

if [ -f "$HOME/.bashrc" ]; then
  {
    cat "$FILTERED"
    [ ! -s "$FILTERED" ] || [ "$(tail -c 1 "$FILTERED" | wc -l)" -eq 1 ] || printf '\n'
    cat "$BLOCK_FILE"
  } > "$HOME/.bashrc"
else
  cp "$BLOCK_FILE" "$HOME/.bashrc"
fi
rm -f "$CURRENT_RC" "$FILTERED"
chmod 644 "$HOME/.bashrc"
log "Managed block written to ~/.bashrc"

# ---- environment.d for systemd user services ------------------------------
mkdir -p "$HOME/.config/environment.d"
ENV_FILE="$HOME/.config/environment.d/90-fedora-ai-dev.conf"
cat > "$ENV_FILE" <<EOF
PATH=$HOME/.local/bin:$HOME/.cargo/bin:$HOME/.bun/bin:/usr/local/go/bin:$HOME/.go/bin:/usr/local/bin:$HOME/bin:/usr/bin:/usr/sbin:/bin:/sbin
GOROOT=/usr/local/go
GOPATH=$HOME/.go
GOPROXY=https://proxy.golang.org,direct
EOF
chmod 644 "$ENV_FILE"
log "Wrote $ENV_FILE"

# Apply to the running systemd user manager as well.
UID_NUM="$(id -u)"
if [ -S "/run/user/$UID_NUM/bus" ]; then
  export XDG_RUNTIME_DIR="/run/user/$UID_NUM"
  export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$UID_NUM/bus"
  systemctl --user set-environment \
    "PATH=$HOME/.local/bin:$HOME/.cargo/bin:$HOME/.bun/bin:/usr/local/go/bin:$HOME/.go/bin:/usr/local/bin:$HOME/bin:/usr/bin:/usr/sbin:/bin:/sbin" \
    "GOROOT=/usr/local/go" \
    "GOPATH=$HOME/.go" \
    "GOPROXY=https://proxy.golang.org,direct"
  log "Updated systemd user manager environment"
else
  log "systemd user bus not available yet; environment.d will apply at user manager start"
fi

log "Phase 7 complete"
