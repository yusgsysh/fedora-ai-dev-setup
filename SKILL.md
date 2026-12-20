---
name: fedora-ai-dev-setup
description: Deploy and verify a complete AI programming environment on Fedora Linux — Go 1.27, Bun, Claude Code, Magpie, T3 Code headless service, base development toolchain, preferred CLI tools, and idempotent shell/systemd configuration. Use when provisioning, repairing, or auditing a Fedora host for AI coding agents, or when asked to install or configure these tools on Fedora.
---

# Fedora AI Dev Environment Setup

Provision a complete, ready-to-use AI programming environment on a Fedora Linux host (Workstation or Server, headless-friendly) with phased, idempotent shell scripts. The scripts detect the environment first, back up shell configuration, install from official sources, configure shell/systemd environment without duplicate PATH entries, and finish with a fresh-login-shell verification.

## When to use

- Setting up a new Fedora machine (including Fedora Server without a desktop) for AI coding agents.
- Repairing or re-verifying an existing Fedora AI dev environment.
- Asked to install Go 1.27, Bun, Claude Code, Magpie, T3 Code headless (phone/browser access), or the preferred CLI tooling (`uv`, `rg`, `fd`, `sd`) on Fedora.

## What it installs

| Component | Official source | Target |
|---|---|---|
| Base toolchain | Fedora `dnf` packages | git, git-lfs, gcc/g++, make, cmake, pkg-config, openssl-devel, sqlite-devel, zlib-ng-compat-devel, 7zip, compression tools, bash-completion |
| Go 1.27 | `go.dev/dl` tarball + manifest SHA-256 verification | `/usr/local/go`, `GOPATH=$HOME/.go`, official `GOPROXY` default |
| Bun | `bun.sh/install` (pinned stable `bun-v1.5.0`) | `$HOME/.bun/bin/bun` |
| Claude Code | `claude.ai/install.sh` (official native build) | `$HOME/.local/bin/claude` |
| Magpie | official installer `usemagpie.ai/install.sh --tui` from `yetone/magpie` | `$HOME/.local/bin/magpie` (terminal build: CLI/TUI/Web UI) |
| T3 Code | official CLI installer `t3.codes/install.sh` from `pingdotgg/t3code` (pinned `0.1.17`) | `$HOME/.local/bin/t3` + systemd user service `t3code.service` |
| Preferred tools | official `cargo-binstall` prebuilt installer + cargo-binstall prebuilt crates | `cargo-binstall`, `uv`/`uvx`, `rg` (ripgrep), `fd` (fd-find), `sd` in `$HOME/.cargo/bin` |

Version pins live at the top of `scripts/02-go.sh`, `scripts/03-bun.sh`, and `scripts/06-t3code.sh`; update them there when a newer stable release is required and confirm the official release exists first.

## Prerequisites

- Fedora Linux x86_64 or aarch64 (tested on Fedora 45 Server Edition and Workstation).
- Passwordless `sudo` for the target user (`sudo -n true` succeeds): required for `dnf`, `/usr/local/go`, and `loginctl enable-linger`.
- Outbound HTTPS access to `go.dev`, `bun.sh`, `claude.ai`, `github.com`, `usemagpie.ai`, `t3.codes`, and Fedora repositories.
- For remote deployment: SSH key-based login (`ssh -o BatchMode=yes user@host true` succeeds). Never pass passwords or tokens as script arguments.

## Quick start

Run from the skill directory (the directory containing this `SKILL.md`):

```bash
# Remote Fedora host over SSH (key auth)
TARGET=user@example.com ./scripts/deploy-remote.sh

# Or directly on the current Fedora host
./scripts/deploy-remote.sh
```

The driver streams each phase script over SSH (or runs it locally), stops on the first failure, and runs verification in a fresh login shell. It is safe to re-run: existing correct installs are detected and skipped, backups are timestamped, and the `~/.bashrc` managed block is replaced in place instead of appended repeatedly.

## Phases

| Script | Purpose |
|---|---|
| `scripts/00-detect.sh` | Read-only system detection: OS/arch, user/sudo, SELinux/firewalld, tools, desktop session, PATH, existing config, resources. |
| `scripts/01-base-deps.sh` | Back up shell configs; install base dnf packages; install `cargo-binstall` and then `uv`, `ripgrep`, `fd-find`, `sd` as prebuilt binaries. |
| `scripts/02-go.sh` | Download official Go tarball, verify SHA-256 against `go.dev/dl/?mode=json`, extract to `/usr/local/go`. |
| `scripts/03-bun.sh` | Install pinned stable Bun via official installer; verify version/revision/`bun pm --help`; smoke-test TS, JS, and `bun test`. |
| `scripts/04-claude-code.sh` | Install Claude Code via Anthropic's official installer. Does not log in or touch API keys. |
| `scripts/05-magpie.sh` | Install Magpie terminal/CLI build with `--tui`; install bash completion (built-in generator if present, otherwise a documented top-level fallback); verify with `--version`/`--help` only. |
| `scripts/07-shell-env.sh` | Write idempotent managed block in `~/.bashrc` (PATH, `GOROOT`, `GOPATH=$HOME/.go`, `BUN_INSTALL`, `GOPROXY`, interactive completions) and `~/.config/environment.d/90-fedora-ai-dev.conf`; update systemd user manager environment. |
| `scripts/06-t3code.sh` | Install T3 Code CLI, generate bash completion, enable lingering, install/repair and restart the systemd user background service. Runs after shell env so the service inherits the final PATH. |
| `scripts/08-verify.sh` | Fresh login-shell verification of versions, `go env`, command resolution, PATH duplicates, T3 service listening/status, completions, and SELinux/firewalld state. |

## Safety and configuration rules

- Backs up existing `~/.bashrc`, `~/.bash_profile`, etc. to `~/.config/fedora-ai-setup/backups/pre-install-<timestamp>/` before any installer runs.
- Preserves existing user configuration and authentication. Never auto-logs in, never asks for or writes API keys, and never triggers Magpie model/quota/API requests.
- Keeps SELinux enforcing and firewalld active; does not disable security controls or perform a full system upgrade.
- Refuses to overwrite an existing `/usr/local/go` or existing Bun binary that has an unexpected version instead of silently replacing it.
- Uses a single managed block in `~/.bashrc` with deduplicated PATH entries; `~/.bash_profile` is left untouched.
- Works on headless Fedora Server: T3 Code runs as a background systemd user service (`127.0.0.1:3773`) with lingering enabled, ready for remote access from the official T3 Code mobile app or `https://app.t3.codes`.

## Manual steps after deployment

These require a human account login and are intentionally not automated:

1. **Claude Code sign-in** (required before T3 Code threads can use Claude):
   ```bash
   ssh user@example.com
   claude    # or: claude auth login
   ```
2. **T3 Code remote access / phone**:
   On the host, run `t3 up --connect --lan --yes` (or `t3 up`) and complete the printed device sign-in link on a phone/browser. Alternatively, on the same LAN, configure `t3 up --lan` and run `t3 pair` to show a QR code. Check state with `t3 status`.
3. **Magpie**: review `magpie --help`, then start `magpie tui` or `magpie web --no-open` when desired. No provider is configured and no quota is consumed by deployment.

## Verification commands

After a run, or to audit an existing host:

```bash
bash scripts/08-verify.sh   # run in a fresh login shell on the target
```

Checks include:

```bash
go version && go env GOROOT GOPATH GOPROXY
bun --version && bun --revision && bun pm --help
claude --version
DO_NOT_TRACK=1 magpie --version
git --version && git lfs version
t3 --version && t3 service status && t3 status
systemctl --user is-active t3code.service
```

## Troubleshooting

- **`sudo -n true` fails**: configure passwordless sudo for the deployment user or run the phase commands interactively with `sudo`; the scripts intentionally fail rather than hanging on a password prompt.
- **Existing `/usr/local/go` or `~/.bun/bin/bun` version mismatch**: scripts stop instead of overwriting. Remove/migrate the existing install manually or align the version pin in the phase script.
- **T3 Connect link expires**: the device code is short-lived; rerun `t3 up --connect --lan --yes` on the host (use an interactive SSH session with `ssh -t user@host`).
- **T3 service does not see a CLI**: confirm the unit is running after `scripts/07-shell-env.sh` and `scripts/06-t3code.sh`, then `t3 service restart`. The driver orders 07 before 06 for this reason.
- **Magpie completion**: Magpie has no built-in completion generator; the script installs a minimal fallback at `~/.local/share/bash-completion/completions/magpie` covering documented top-level commands.
