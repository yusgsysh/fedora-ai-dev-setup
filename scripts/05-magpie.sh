#!/usr/bin/env bash
# Phase 5: install Magpie terminal/CLI build (--tui) via official installer and
# configure bash completion. Existing config in ~/.config/magpie is preserved.
# Verification only uses --version/--help; no daemon, model or API requests.
set -euo pipefail

export PATH="$HOME/.local/bin:$PATH"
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

log "Phase 5 complete"
