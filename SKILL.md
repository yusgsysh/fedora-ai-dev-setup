---
name: fedora-ai-dev-setup
description: Deploy and verify a complete AI programming environment on Fedora Linux — Go 1.27, Bun, Claude Code, Magpie, T3 Code headless service, base development toolchain, preferred CLI tools (RTK, uv, rg, fd, sd), and idempotent shell/systemd configuration. Use when provisioning, repairing, or auditing a Fedora host for AI coding agents, or when asked to install or configure these tools on Fedora.
---

# Fedora AI Dev Environment Setup

Provision a complete, ready-to-use AI programming environment on a Fedora Linux host (Workstation or Server, headless-friendly) with phased, idempotent shell scripts. The scripts detect the environment first, back up shell configuration, install from official sources, configure shell/systemd environment without duplicate PATH entries, and finish with a fresh-login-shell verification.

## When to use

- Setting up a new Fedora machine (including Fedora Server without a desktop) for AI coding agents.
- Repairing or re-verifying an existing Fedora AI dev environment.
- Asked to install Go 1.27, Bun, Claude Code, Magpie, T3 Code headless (phone/browser access), GitHub CLI (`gh`), or the preferred CLI tooling (`rtk`, `uv`, `rg`, `fd`, `sd`) on Fedora.

## What it installs

| Component | Official source | Target |
|---|---|---|
| Base toolchain | Fedora `dnf` packages | git, git-lfs, `gh` (GitHub CLI), gcc/g++, make, cmake, pkg-config, openssl-devel, sqlite-devel, zlib-ng-compat-devel, 7zip, compression tools, bash-completion |
| Go 1.27 | `go.dev/dl` tarball + manifest SHA-256 verification | `/usr/local/go`, `GOPATH=$HOME/.go`, official `GOPROXY` default |
| Bun | `bun.sh/install` (pinned stable `bun-v1.5.0`) | `$HOME/.bun/bin/bun` |
| Claude Code | `claude.ai/install.sh` (official native build) | `$HOME/.local/bin/claude` |
| Magpie | official installer `usemagpie.ai/install.sh --tui` from `yetone/magpie` | `$HOME/.local/bin/magpie` (terminal build: CLI/TUI/Web UI) + systemd user service `magpie.service` running gateway-only `magpie serve` on `127.0.0.1:3425` (`--no-web`) |
| T3 Code | official CLI installer `t3.codes/install.sh` from `pingdotgg/t3code` (pinned `0.1.17`) | `$HOME/.local/bin/t3` + systemd user service `t3code.service`; LAN pairing on `0.0.0.0:3773` with firewalld `3773/tcp` opened when active |
| Preferred tools | official `cargo-binstall` prebuilt installer + cargo-binstall prebuilt crates | `cargo-binstall`, `uv`/`uvx`, `rg` (ripgrep), `fd` (fd-find), `sd` in `$HOME/.cargo/bin` |
| RTK | official installer `raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh` (checksum-verified GitHub release binary) | `$HOME/.local/bin/rtk` |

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
| `scripts/01-base-deps.sh` | Back up shell configs; install base dnf packages (including GitHub CLI `gh`); install `cargo-binstall` and then `uv`, `ripgrep`, `fd-find`, `sd` as prebuilt binaries; install RTK from its official installer to `$HOME/.local/bin/rtk` (skips if already present). |
| `scripts/02-go.sh` | Download official Go tarball, verify SHA-256 against `go.dev/dl/?mode=json`, extract to `/usr/local/go`. |
| `scripts/03-bun.sh` | Install pinned stable Bun via official installer; verify version/revision/`bun pm --help`; smoke-test TS, JS, and `bun test`. |
| `scripts/04-claude-code.sh` | Install Claude Code via Anthropic's official installer. Does not log in or touch API keys. |
| `scripts/05-magpie.sh` | Install Magpie terminal/CLI build with `--tui`; install bash completion (built-in generator if present, otherwise a documented top-level fallback); install the official background gateway service (`magpie daemon install --no-web`, systemd user unit `magpie.service`, loopback `127.0.0.1:3425`) so agents stay connected after the TUI/web UI closes; verify with `--version`/`--help` and `magpie daemon status`. |
| `scripts/07-shell-env.sh` | Write idempotent managed block in `~/.bashrc` (PATH, `GOROOT`, `GOPATH=$HOME/.go`, `BUN_INSTALL`, `GOPROXY`, interactive completions) and `~/.config/environment.d/90-fedora-ai-dev.conf`; update systemd user manager environment. |
| `scripts/06-t3code.sh` | Install T3 Code CLI, generate bash completion, enable lingering, install/repair and restart the systemd user background service, enable LAN pairing (`t3 up --lan --no-connect --yes`), and configure firewalld for `3773/tcp` idempotently (any source by default; `T3_FIREWALL_SOURCE=10.0.0.0/24` restricts to a CIDR; `T3_ENABLE_LAN=0` skips LAN/firewall). Runs after shell env so the service inherits the final PATH. |
| `scripts/08-verify.sh` | Fresh login-shell verification of versions, `go env`, command resolution, PATH duplicates, T3 service listening/status, completions, and SELinux/firewalld state. |

## Safety and configuration rules

- Backs up existing `~/.bashrc`, `~/.bash_profile`, etc. to `~/.config/fedora-ai-setup/backups/pre-install-<timestamp>/` before any installer runs.
- Preserves existing user configuration and authentication. Never auto-logs in, never asks for or writes API keys, and never triggers Magpie model/quota/API requests. Magpie's gateway runs as a `magpie.service` systemd user unit with `--no-web` on loopback `127.0.0.1:3425` so agents remain connected when `magpie tui`/`magpie web` exits; deployment configures no providers/model calls itself.
- Keeps SELinux enforcing and firewalld active; does not disable security controls or perform a full system upgrade. The T3 phase only adds a firewalld rule for `3773/tcp` when firewalld is active: any source by default (matching LAN pairing), or a source-restricted IPv4 rich rule when `T3_FIREWALL_SOURCE=10.0.0.0/24` is set. Set `T3_ENABLE_LAN=0` to skip LAN mode and leave firewall rules untouched.
- Refuses to overwrite an existing `/usr/local/go` or existing Bun binary that has an unexpected version instead of silently replacing it.
- Uses a single managed block in `~/.bashrc` with deduplicated PATH entries; `~/.bash_profile` is left untouched.
- Works on headless Fedora Server: T3 Code runs as a background systemd user service listening on `0.0.0.0:3773` in LAN mode (`Local network on`, `T3 Connect off`) with lingering enabled, ready for pairing from the official T3 Code mobile app over the same LAN.

## Manual steps after deployment

These require a human account login and are intentionally not automated:

1. **Claude Code sign-in** (required before T3 Code threads can use Claude):
   ```bash
   ssh user@example.com
   claude    # or: claude auth login
   ```
2. **T3 Code phone pairing over LAN** (no T3 Connect account required):
   The deploy script already ran `t3 up --lan --no-connect --yes` and, when firewalld is active, opened `3773/tcp` (any source by default; restrict with `T3_FIREWALL_SOURCE` when deploying). On the host, run `t3 pair` in an SSH session and scan the QR code with the official T3 Code mobile app, or add the environment manually in the app using address `http://<host>:3773` and the pairing code. Check state with `t3 status` (expect `Local network on` and `T3 Connect off`). Pairing codes are equivalent to passwords: do not share them; they expire (default 5 minutes), and sessions unused for 30 days require re-pairing. The hosted `https://app.t3.codes` page requires HTTPS (T3 Connect or a Tailscale HTTPS front) and cannot connect to a plain HTTP LAN address.
3. **Magpie**: the gateway already runs as the `magpie.service` systemd user service on loopback `127.0.0.1:3425` (`magpie daemon status` to check; `journalctl --user -u magpie -f` for logs), so agents wired to Magpie stay connected even when no `magpie tui`/`magpie web` window is open. Review `magpie --help`, then start `magpie tui` or `magpie web --no-open` when you want the UI; TUI/web only serve the gateway while open if no background service is running. No provider is configured and no quota is consumed by deployment.
4. **GitHub CLI (optional)**: `gh` is installed but not authenticated. Run `gh auth login` yourself if you want to use GitHub from the host; the scripts never write or copy credentials.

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
DO_NOT_TRACK=1 magpie daemon status
systemctl --user is-active magpie.service
ss -ltn | rg ':3425'
git --version && git lfs version
gh --version
rtk --version && rtk --help >/dev/null
t3 --version && t3 service status && t3 status
systemctl --user is-active t3code.service
ss -ltn | rg ':3773'
sudo firewall-cmd --list-ports
sudo firewall-cmd --list-rich-rules
```

## Troubleshooting

- **`sudo -n true` fails**: configure passwordless sudo for the deployment user or run the phase commands interactively with `sudo`; the scripts intentionally fail rather than hanging on a password prompt.
- **Existing `/usr/local/go` or `~/.bun/bin/bun` version mismatch**: scripts stop instead of overwriting. Remove/migrate the existing install manually or align the version pin in the phase script.
- **Phone pairing shows `Transport error`**: confirm the host is in LAN mode (`t3 up --lan --no-connect --yes`; `t3 status` shows `Local network on`), listening on `0.0.0.0:3773` (`ss -ltn | rg ':3773'`), and that firewalld allows `3773/tcp` (`sudo firewall-cmd --list-ports` / `--list-rich-rules`). If `T3_FIREWALL_SOURCE` was set, ensure the phone is inside that CIDR, or reopen for any source with `sudo firewall-cmd --permanent --add-port=3773/tcp && sudo firewall-cmd --reload`. The phone and host must be on the same LAN, and the app must use `http://<host>:3773` (the hosted `app.t3.codes` needs HTTPS/T3 Connect).
- **Optional T3 Connect web access**: only if hosted browser access is wanted, run `t3 up --connect --lan --yes` on the host (interactive SSH via `ssh -t user@host`) and complete the printed device sign-in link; this is separate from plain LAN pairing. Device codes expire quickly; rerun to get a new one.
- **Magpie gateway stops when `magpie tui` exits**: the background service is not running; run `magpie daemon install --no-web` (or `magpie daemon restart`), then confirm `magpie daemon status` and that `127.0.0.1:3425` is listening. `magpie tui`, `magpie web`, and `magpie serve` only provide the gateway while they are open; agents connected to Magpie lose it when the last one exits unless `magpie.service` is running.
- **T3 service does not see a CLI**: confirm the unit is running after `scripts/07-shell-env.sh` and `scripts/06-t3code.sh`, then `t3 service restart`. The driver orders 07 before 06 for this reason.
- **Magpie completion**: Magpie has no built-in completion generator; the script installs a minimal fallback at `~/.local/share/bash-completion/completions/magpie` covering documented top-level commands.
