#!/usr/bin/env bash
# Phase 5: install Magpie terminal/CLI build (--tui) via official installer,
# configure bash completion, and install the official background gateway
# service (systemd user unit, gateway-only on loopback) so agents connected to
# Magpie stay reachable after the TUI/web UI closes. Existing config in
# ~/.config/magpie is preserved; deployment configures no providers and sends
# no model requests.
set -euo pipefail

for _d in "$HOME/.local/bin" "$HOME/.cargo/bin" "$HOME/.bun/bin" "/usr/local/go/bin" "$HOME/.go/bin"; do
  case ":$PATH:" in
    *":$_d:"*) ;;
    *) PATH="$_d:$PATH" ;;
  esac
done
export PATH
unset _d
MAGPIE="$HOME/.local/bin/magpie"

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

if [ -x "$MAGPIE" ]; then
  log "Magpie already installed at $MAGPIE"
else
  log "Installing Magpie terminal build (CLI/TUI/Web UI) via official installer --tui"
  curl -fsSL https://usemagpie.ai/install.sh | sh -s -- --tui
fi

[ -x "$MAGPIE" ] || die "magpie binary missing at $MAGPIE"
log "magpie --version: $(DO_NOT_TRACK=1 "$MAGPIE" --version)"
DO_NOT_TRACK=1 "$MAGPIE" --help >/dev/null
log "magpie --help: OK"

# Configure bash completion. Magpie has no built-in shell-completion generator,
# so use it if present, otherwise install a minimal fallback covering the
# documented top-level CLI commands.
COMP_DIR="$HOME/.local/share/bash-completion/completions"
mkdir -p "$COMP_DIR"
if [ ! -s "$COMP_DIR/magpie" ]; then
  TMP="$(mktemp)"
  if DO_NOT_TRACK=1 "$MAGPIE" completion bash >"$TMP" 2>/dev/null && [ -s "$TMP" ]; then
    install -m 644 "$TMP" "$COMP_DIR/magpie"
    log "Installed built-in bash completion: $COMP_DIR/magpie"
  else
    cat > "$TMP" <<'COMPLETION'
# Bash completion for magpie.
# Magpie does not ship a completion generator; this fallback covers the
# documented top-level CLI commands and common subcommands/options.
_magpie() {
  local cur prev
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD-1]}"
  local cmds="tray panel autostart tui web ls save use profiles rename rm backup restore uninstall data webdav s3 github azure drive library artifacts providers presets provider import models model visible search groups group accounts claude-code plugin serve daemon healthcheck status mtls lan https heap cpu goroutines log gateway-key mcp fast-tools tools tool usage sessions quota statusline sync agents agent settings update licenses"
  local agents="claude cc codex gemini opencode oc mimocode deveco pi goose cursor zed copilot crush aside"
  local opts="--help -h --version --json --yes --lan --web --gateway --no-open --no-web --addr --tls-cert --tls-key --csv --path --force --proxy --mirror --keep-data --no-keys --timeout --days --limit --agent --model --provider --account --folder"

  if (( COMP_CWORD == 1 )); then
    COMPREPLY=( $(compgen -W "$cmds $agents" -- "$cur") )
    return 0
  fi

  case "${COMP_WORDS[1]}" in
    autostart|lan|mtls|visible) COMPREPLY=( $(compgen -W "on off list revoke issue trust untrust import remove ca all" -- "$cur") ) ;;
    daemon) COMPREPLY=( $(compgen -W "install uninstall start stop restart status web" -- "$cur") ) ;;
    provider) COMPREPLY=( $(compgen -W "add key models test rm fallback" -- "$cur") ) ;;
    model) COMPREPLY=( $(compgen -W "name efforts api" -- "$cur") ) ;;
    group) COMPREPLY=( $(compgen -W "add set rm help" -- "$cur") ) ;;
    accounts|agent) COMPREPLY=( $(compgen -W "$agents" -- "$cur") ) ;;
    backup|restore|uninstall|import|save|use|rm|rename) COMPREPLY=( $(compgen -W "$opts" -- "$cur") ) ;;
    *) COMPREPLY=( $(compgen -W "$opts" -- "$cur") ) ;;
  esac
  return 0
}
complete -o default -F _magpie magpie
COMPLETION
    install -m 644 "$TMP" "$COMP_DIR/magpie"
    log "No built-in completion generator; installed fallback bash completion: $COMP_DIR/magpie"
  fi
  rm -f "$TMP"
else
  log "Bash completion already present: $COMP_DIR/magpie"
fi

# Keep Magpie's gateway available without an open TUI/web UI by using the
# official background service. --no-web serves the gateway only on loopback;
# the systemd user unit is enabled/started and restarted on failure.
UID_NUM="$(id -u)"
for _i in 1 2 3 4 5 6 7 8 9 10; do
  [ -S "/run/user/$UID_NUM/bus" ] && break
  sleep 1
done
if [ -S "/run/user/$UID_NUM/bus" ]; then
  export XDG_RUNTIME_DIR="/run/user/$UID_NUM"
  export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
  log "Installing/repairing Magpie background gateway service (gateway only, loopback)"
  DO_NOT_TRACK=1 "$MAGPIE" daemon install --no-web
  log "Magpie daemon status"
  DO_NOT_TRACK=1 "$MAGPIE" daemon status || die "magpie daemon status failed"
else
  die "systemd user bus not found at /run/user/$UID_NUM/bus; cannot install Magpie gateway service"
fi

log "Phase 5 complete"
