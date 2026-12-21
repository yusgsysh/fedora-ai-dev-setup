#!/usr/bin/env bash
# Phase 1: backup user shell config, install base dev dependencies (including
# GitHub CLI gh), install uv / ripgrep / fd / sd from prebuilt binaries via
# cargo-binstall, and install RTK from its official installer.
set -euo pipefail

log() { printf '\n[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

BASE_DIR="$HOME/.config/fedora-ai-setup"
BACKUP_DIR="$BASE_DIR/backups/pre-install-$(date '+%Y%m%d-%H%M%S')"
mkdir -p "$BACKUP_DIR"

# Back up shell configs before any installer touches them.
for f in "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile" "$HOME/.zshenv" "$HOME/.zshrc"; do
  if [ -f "$f" ]; then
    cp -a "$f" "$BACKUP_DIR/$(basename "$f")"
  fi
done
if [ -d "$HOME/.config/environment.d" ]; then
  cp -a "$HOME/.config/environment.d" "$BACKUP_DIR/environment.d"
fi
printf '%s\n' "$BACKUP_DIR" > "$BASE_DIR/latest-backup-path"
log "Shell config backup: $BACKUP_DIR"

if ! sudo -n true 2>/dev/null; then
  die "passwordless sudo is required for dnf and /usr/local installation"
fi

PACKAGES=(
  git git-lfs gh gcc gcc-c++ make cmake pkgconf-pkg-config
  openssl-devel sqlite-devel zlib-ng-compat-devel
  unzip zip xz tar 7zip bzip2 gzip bash-completion
)

log "Installing base development packages with dnf"
sudo -n dnf install -y "${PACKAGES[@]}"

log "Verifying base development packages"
for p in "${PACKAGES[@]}"; do
  rpm -q "$p" >/dev/null 2>&1 || die "package missing after install: $p"
done
for f in /usr/include/openssl/ssl.h /usr/include/sqlite3.h /usr/include/zlib.h; do
  [ -f "$f" ] || die "development header missing: $f"
done
[ -x /usr/bin/7z ] || die "7z binary missing"
command -v git >/dev/null || die "git missing"
command -v gh >/dev/null || die "gh missing"
command -v cmake >/dev/null || die "cmake missing"
command -v pkg-config >/dev/null || die "pkg-config missing"
log "gh --version: $(gh --version | head -1)"
log "Base packages OK"

# Install cargo-binstall from its official prebuilt release (no Rust toolchain needed).
CARGO_BIN="$HOME/.cargo/bin"
CB="$CARGO_BIN/cargo-binstall"
if [ ! -x "$CB" ]; then
  log "Installing cargo-binstall (official prebuilt installer)"
  curl -fsSL https://raw.githubusercontent.com/cargo-bins/cargo-binstall/main/install-from-binstall-release.sh | sh
fi
[ -x "$CB" ] || die "cargo-binstall was not installed to $CB"

# Install uv, ripgrep, fd-find, sd as prebuilt binaries via cargo-binstall.
install_via_binstall() {
  local crate="$1" bin="$2"
  if [ -x "$CARGO_BIN/$bin" ]; then
    log "$crate already installed: $CARGO_BIN/$bin"
    return 0
  fi
  log "cargo-binstall: installing $crate"
  "$CB" -y "$crate"
  [ -x "$CARGO_BIN/$bin" ] || die "expected binary missing after cargo-binstall $crate: $CARGO_BIN/$bin"
}
install_via_binstall uv uv
install_via_binstall ripgrep rg
install_via_binstall fd-find fd
install_via_binstall sd sd
[ -x "$CARGO_BIN/uvx" ] || die "uvx missing after cargo-binstall uv"

# Install RTK from its official installer (checksum-verified GitHub release binary).
# $HOME/.local/bin is added to PATH by phase 07's managed shell block.
RTK_DIR="$HOME/.local/bin"
RTK_BIN="$RTK_DIR/rtk"
if [ -x "$RTK_BIN" ]; then
  log "rtk already installed: $RTK_BIN"
else
  log "Installing rtk via official installer"
  mkdir -p "$RTK_DIR"
  curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh | RTK_INSTALL_DIR="$RTK_DIR" sh
fi
[ -x "$RTK_BIN" ] || die "rtk binary missing after install: $RTK_BIN"
"$RTK_BIN" --version
"$RTK_BIN" --help >/dev/null

export PATH="$CARGO_BIN:$PATH"
log "Installed preferred tools"
uv --version
rg --version | head -1
fd --version
sd --version
cargo-binstall --help >/dev/null
log "Phase 1 complete"
