# fedora-ai-dev-setup

一个用于 **Fedora Linux** 的 Claude Code Skill：通过分阶段、幂等、可重复执行的 Shell 脚本，一键部署完整的 AI 编程开发环境（支持 Workstation 与无桌面 Server Edition）。

## 包含内容

- **`SKILL.md`**：Claude Code Skill 定义（触发条件、流程、安全约束、手动后续步骤）
- **`scripts/deploy-remote.sh`**：部署驱动脚本，支持通过 SSH 远程执行或在本机直接执行
- **`scripts/00-detect.sh` … `scripts/08-verify.sh`**：分阶段安装与验收脚本

## 安装的软件

| 软件 | 来源 | 说明 |
|---|---|---|
| Go 1.27 | 官方 `go.dev/dl` 压缩包 + 官方清单 SHA-256 校验 | 安装到 `/usr/local/go`；`GOPATH=$HOME/.go` |
| Bun | 官方 `bun.sh/install`（固定稳定版 `bun-v1.5.0`） | 安装到 `$HOME/.bun/bin` |
| Claude Code | Anthropic 官方 `claude.ai/install.sh` | 安装到 `$HOME/.local/bin/claude`，不自动登录 |
| Magpie | 官方 `yetone/magpie` 安装脚本 `--tui` | 终端版（CLI/TUI/Web UI）+ systemd 用户服务 `magpie.service`，以 `--no-web` 常驻本地网关 `127.0.0.1:3425`，`magpie tui` 退出后 Agent 仍可连接；不配置 provider、不消耗额度 |
| T3 Code | 官方 `pingdotgg/t3code` CLI 安装脚本（固定 `0.1.17`） | 无头服务模式，systemd 用户服务 + lingering；默认纯 LAN 配对（关闭 T3 Connect），监听 `0.0.0.0:3773`，firewalld 启用时放行 `3773/tcp` |
| 基础开发依赖 | Fedora 官方仓库 `dnf` | git、git-lfs、`gh`（GitHub CLI）、gcc/g++、make、cmake、pkg-config、openssl-devel、sqlite-devel、zlib-ng-compat-devel、7zip、压缩工具、bash-completion |
| 偏好工具 | 官方 `cargo-binstall` 预编译安装 | `cargo-binstall`、`uv`/`uvx`、`rg`、`fd`、`sd` 安装到 `$HOME/.cargo/bin` |
| RTK | 官方 `rtk-ai/rtk` 安装脚本（下载 GitHub Release 并校验 SHA-256） | 安装到 `$HOME/.local/bin/rtk`，用于压缩命令输出 |

## 环境要求

- Fedora Linux（x86_64 或 aarch64；已在 Fedora 45 Server / Workstation 验证）
- 目标用户可免密执行 `sudo -n true`（用于 `dnf`、`/usr/local/go` 和 `loginctl enable-linger`）
- 可访问 `go.dev`、`bun.sh`、`claude.ai`、`github.com`、`usemagpie.ai`、`t3.codes` 和 Fedora 仓库
- 远程部署需要 SSH 密钥免密登录（`ssh -o BatchMode=yes user@host true`）
- 目标主机上的 Shell 为 Bash（脚本会写入 `~/.bashrc` 受管块并创建 `environment.d` 配置）

## 使用方式

```bash
# 通过 SSH 部署到远程 Fedora 主机（使用密钥认证）
TARGET=user@example.com ./scripts/deploy-remote.sh

# 或直接在当前 Fedora 主机上执行
./scripts/deploy-remote.sh

# 可选：仅允许指定 IPv4 来源网段访问 T3 的 3773 端口（默认允许任意来源）
T3_FIREWALL_SOURCE=10.0.0.0/24 TARGET=user@example.com ./scripts/deploy-remote.sh

# 可选：不启用 T3 LAN 模式、不改防火墙（仅保留本机回环访问）
T3_ENABLE_LAN=0 TARGET=user@example.com ./scripts/deploy-remote.sh
```

脚本按阶段执行并在首次失败时停止，最后会在新的登录 Shell 中验证所有命令、PATH、T3 服务状态等。重复执行是安全的：已安装且版本正确的软件会跳过，Shell 配置修改前会先备份到 `~/.config/fedora-ai-setup/backups/`；firewalld 规则使用 `--query-port` / `--query-rich-rule` 检查后再添加，不会重复写入。

## 部署后需要手动完成的步骤

1. **登录 Claude Code**（T3 Code 创建线程前需要已登录的 Agent）：
   ```bash
   ssh user@example.com
   claude          # 或 claude auth login
   ```
2. **T3 Code 手机配对（纯 LAN，无需 T3 Connect）**：
   部署脚本已执行 `t3 up --lan --no-connect --yes`，并在 firewalld 启用时永久放行 `3773/tcp`（默认允许任意来源；如需限制来源网段，部署时设置 `T3_FIREWALL_SOURCE=10.0.0.0/24`）。在目标主机执行 `t3 pair`，用手机上的官方 T3 Code App 扫描二维码；或在 App 中手动添加环境，地址填 `http://<主机地址>:3773` 并输入配对码。`t3 status` 应显示 `Local network on`、`T3 Connect off`。配对码等同于密码，不要泄露；默认 5 分钟过期，30 天未使用的会话需要重新配对。托管页面 `https://app.t3.codes` 需要 HTTPS（T3 Connect 或 Tailscale HTTPS），不能直接连接纯 HTTP 的 LAN 地址。
3. **Magpie**：网关已由 systemd 用户服务 `magpie.service` 常驻在本地回环 `127.0.0.1:3425`（仅网关、不启用 Web 页面，可用 `magpie daemon status` 查看状态、`journalctl --user -u magpie -f` 查看日志），退出 `magpie tui` 或 `magpie web` 后接入 Magpie 的 Agent 仍可连接；仅在需要界面时执行 `magpie tui` 或 `magpie web --no-open`。如果未运行常驻服务，TUI/Web 只在打开期间提供网关。按需执行 `magpie --help` 并自行配置 provider。
4. **GitHub CLI（可选）**：`gh` 已安装但未自动登录；如需在目标主机使用 GitHub，请手动执行 `gh auth login`，脚本不会写入或复制认证信息。

## 安全设计

- 修改 Shell 配置前自动备份，原配置内容保留
- 不自动执行任何账号登录，不索取或写入 API Key
- 不自动消耗 Magpie 模型额度或发起不必要的 API 请求；Magpie 网关通过官方 `magpie daemon install --no-web` 注册为 `magpie.service` 用户服务，仅监听回环 `127.0.0.1:3425`，避免 `magpie tui` 退出后 Agent 断连
- 不关闭 SELinux、不关闭 firewalld、不执行系统大版本升级；T3 LAN 模式仅在 firewalld 启用时幂等放行 `3773/tcp`（默认任意来源，可用 `T3_FIREWALL_SOURCE` 限制为指定 IPv4 网段；`T3_ENABLE_LAN=0` 可跳过 LAN 与防火墙配置）
- 统一管理 `~/.bashrc` 受管块，PATH 去重，不重复追加
- 已存在但版本不符的 Go / Bun 安装不会被静默覆盖，脚本会停止并提示

## 目录结构

```text
.
├── SKILL.md                  # Claude Code Skill 定义
├── README.md                 # 项目说明
└── scripts
    ├── deploy-remote.sh      # 部署驱动脚本（远程 SSH / 本地）
    ├── 00-detect.sh          # 系统环境检测（只读）
    ├── 01-base-deps.sh       # 备份配置、基础依赖（含 gh）、cargo-binstall 偏好工具、RTK
    ├── 02-go.sh              # Go 1.27 官方安装与校验
    ├── 03-bun.sh             # Bun 稳定版安装与 TS/JS 冒烟测试
    ├── 04-claude-code.sh     # Claude Code 官方安装
    ├── 05-magpie.sh          # Magpie CLI/TUI/Web、Bash 补全与常驻网关服务
    ├── 06-t3code.sh          # T3 Code 无头 CLI、systemd 用户服务、LAN 配对与 firewalld
    ├── 07-shell-env.sh       # Shell 环境、environment.d、systemd 用户环境
    └── 08-verify.sh          # 新登录 Shell 最终验收
```

## 作为 Claude Code Skill 使用

将本仓库克隆到 Claude Code 的 skills 目录：

```bash
git clone <repo-url> ~/.claude/skills/fedora-ai-dev-setup
```

之后在 Claude Code 中提到“在 Fedora 上部署 AI 开发环境 / 安装 Go 1.27、Bun、Claude Code、Magpie、T3 Code”等需求时，即可触发该 Skill。
