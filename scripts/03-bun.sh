#!/usr/bin/env bash
# Phase 3: install official stable Bun and verify TS/JS support.
set -euo pipefail

BUN_VERSION="1.5.0"
export BUN_INSTALL="$HOME/.bun"
BUN="$BUN_INSTALL/bin/bun"

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

if [ -x "$BUN" ]; then
  current="$("$BUN" --version)"
  if [ "$current" = "$BUN_VERSION" ]; then
    log "Bun $BUN_VERSION already installed at $BUN"
  else
    die "$BUN exists with version $current; expected $BUN_VERSION (refusing to overwrite)"
  fi
else
  log "Installing Bun v$BUN_VERSION via official installer"
  # SHELL=/bin/false makes the official installer skip editing shell rc files;
  # PATH is managed idempotently in phase 07 instead.
  curl -fsSL https://bun.sh/install | SHELL=/bin/false bash -s "bun-v${BUN_VERSION}"
fi

[ -x "$BUN" ] || die "bun binary missing at $BUN"
[ "$("$BUN" --version)" = "$BUN_VERSION" ] || die "unexpected bun version: $("$BUN" --version)"

log "bun --version: $("$BUN" --version)"
log "bun --revision: $("$BUN" --revision)"
"$BUN" pm --help >/dev/null
log "bun pm --help: OK"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/hello.ts" <<'TS'
const msg: string = "bun-ts-ok";
const nums: number[] = [1, 2, 3];
console.log(`${msg}:${nums.reduce((a, b) => a + b, 0)}`);
TS
out="$("$BUN" run "$TMP/hello.ts")"
[ "$out" = "bun-ts-ok:6" ] || die "TypeScript smoke test failed: $out"

cat > "$TMP/hello.js" <<'JS'
console.log("bun-js-ok");
JS
out="$("$BUN" run "$TMP/hello.js")"
[ "$out" = "bun-js-ok" ] || die "JavaScript smoke test failed: $out"

cat > "$TMP/smoke.test.ts" <<'TS'
import { expect, test } from "bun:test";
test("ts test runner", () => {
  const value: number = 1 + 1;
  expect(value).toBe(2);
});
TS
(cd "$TMP" && "$BUN" test ./smoke.test.ts >/dev/null) || die "bun test smoke test failed"
log "Bun TS/JS runtime and test runner smoke tests passed"
log "Phase 3 complete"
