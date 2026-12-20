#!/usr/bin/env bash
# Phase 4: install Claude Code via Anthropic's official installer. No login, no API key.
set -euo pipefail

export PATH="$HOME/.local/bin:$PATH"
CLAUDE="$HOME/.local/bin/claude"

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

if [ -x "$CLAUDE" ]; then
  log "Claude Code already installed at $CLAUDE"
else
  log "Installing Claude Code via official installer (stable channel)"
  curl -fsSL https://claude.ai/install.sh | bash
fi

[ -x "$CLAUDE" ] || die "claude binary missing at $CLAUDE"
log "claude --version: $("$CLAUDE" --version)"
log "Phase 4 complete (login intentionally not performed)"
