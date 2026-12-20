#!/usr/bin/env bash
# Idempotent deployment driver for the Fedora AI development environment.
# Usage:
#   TARGET=user@example.com ./scripts/deploy-remote.sh   # run phases on a remote Fedora host over SSH
#   ./scripts/deploy-remote.sh                           # run phases on the current Fedora host
# Each phase script is executed sequentially; failure stops the run.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${TARGET:-}"
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=10)

# Forward optional T3 LAN/firewall overrides to the remote phase script.
REMOTE_ENV_PREFIX=""
for var in T3_ENABLE_LAN T3_FIREWALL_SOURCE; do
  val="${!var:-}"
  if [ -n "$val" ]; then
    printf -v REMOTE_ENV_PREFIX '%s%s=%q ' "$REMOTE_ENV_PREFIX" "$var" "$val"
  fi
done

run_phase() {
  local name="$1" login="${2:-no}"
  printf '\n================ %s ================\n' "$name"
  if [ -n "$TARGET" ]; then
    if [ "$login" = "yes" ]; then
      ssh "${SSH_OPTS[@]}" "$TARGET" "${REMOTE_ENV_PREFIX}bash -l -s" < "$SCRIPT_DIR/$name"
    else
      ssh "${SSH_OPTS[@]}" "$TARGET" "${REMOTE_ENV_PREFIX}bash -s" < "$SCRIPT_DIR/$name"
    fi
  else
    if [ "$login" = "yes" ]; then
      bash -l "$SCRIPT_DIR/$name"
    else
      bash "$SCRIPT_DIR/$name"
    fi
  fi
}

if [ -n "$TARGET" ]; then
  ssh "${SSH_OPTS[@]}" "$TARGET" 'echo "target: $(hostname) ($(id -un))"'
else
  echo "target: localhost ($(id -un))"
fi

run_phase 00-detect.sh
run_phase 01-base-deps.sh
run_phase 02-go.sh
run_phase 03-bun.sh
run_phase 04-claude-code.sh
run_phase 05-magpie.sh
# Configure shell/systemd user environment before installing the T3 service so
# the service inherits the final PATH for agent CLIs.
run_phase 07-shell-env.sh
run_phase 06-t3code.sh
run_phase 08-verify.sh yes

printf '\nAll phases completed.\n'
