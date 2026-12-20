#!/usr/bin/env bash
# Phase 2: install official Go 1.27.5 toolchain into /usr/local/go.
set -euo pipefail

GO_VERSION="1.27.5"
DEST="/usr/local/go"

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

case "$(uname -m)" in
  x86_64) GOARCH="amd64" ;;
  aarch64) GOARCH="arm64" ;;
  *) die "unsupported architecture: $(uname -m)" ;;
esac

if [ -x "$DEST/bin/go" ]; then
  current="$("$DEST/bin/go" version)"
  case "$current" in
    *"go${GO_VERSION} "*) log "Go ${GO_VERSION} already installed: $current"; echo "$current"; exit 0 ;;
    *) die "$DEST exists with unexpected version: $current (refusing to overwrite)" ;;
  esac
fi

if [ -e "$DEST" ]; then
  die "$DEST already exists but does not contain Go ${GO_VERSION}; refusing to overwrite"
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

FILE="go${GO_VERSION}.linux-${GOARCH}.tar.gz"
log "Fetching official Go download manifest"
curl -fsSL --retry 3 "https://go.dev/dl/?mode=json" -o "$TMP/go-dl.json"

EXPECTED="$(jq -r --arg f "$FILE" '[.[].files[] | select(.filename == $f) | .sha256][0] // empty' "$TMP/go-dl.json")"
[ -n "$EXPECTED" ] || die "official go.dev manifest does not list $FILE"
log "Downloading https://go.dev/dl/$FILE"
curl -fsSL --retry 3 "https://go.dev/dl/$FILE" -o "$TMP/$FILE"

ACTUAL="$(sha256sum "$TMP/$FILE" | awk '{print $1}')"
if [ "$ACTUAL" != "$EXPECTED" ]; then
  die "SHA-256 mismatch for $FILE (expected $EXPECTED, got $ACTUAL)"
fi
log "SHA-256 verified: $ACTUAL"

log "Extracting to $DEST"
sudo -n tar -C /usr/local -xzf "$TMP/$FILE"

current="$("$DEST/bin/go" version)"
case "$current" in
  *"go${GO_VERSION} "*) log "Installed: $current" ;;
  *) die "unexpected go version after install: $current" ;;
esac
echo "$current"
