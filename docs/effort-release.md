# Jcode 推理等级分支：免编译安装

这是 `xiaokuang95/jcode` 的 `fix/reasoning-effort-master` 分支，非上游官方版本。[查看最新发布](https://github.com/xiaokuang95/jcode/releases/latest)。不需要 Rust 或 Git。安装包不含个人配置、账号或密钥。

## macOS 和 Linux

在新机器上用 Bash 运行以下命令。也可以先单独下载并检查 [安装脚本](../scripts/install_effort.sh)。它会根据 `uname -s` 和 `uname -m` 选择最新发布的二进制，验证 SHA-256 和程序版本，安装到当前用户目录，切换共享后台版本并请求平滑重载。

```bash
curl -fsSL https://raw.githubusercontent.com/xiaokuang95/jcode/fix/reasoning-effort-master/scripts/install_effort.sh -o install_effort.sh
bash install_effort.sh
export PATH="$HOME/.local/bin:$PATH"
jcode --no-update version --json
```

- 如果 `~/.local/bin` 尚未加入 PATH，请将上面的 `export` 加到 `~/.zshrc` 或 `~/.bashrc`。安装器不会修改你的 shell 配置，不需要 `sudo`。
- 安装器保留 `stable` 和旧的版本目录，不覆盖同名普通文件。设置 `JCODE_SKIP_SERVER_RELOAD=1` 可推迟重载，之后执行 `jcode --no-update server reload --json`。已打开的终端客户端可退出后重新打开以刷新界面。
- 更新时重新执行安装脚本即可。固定到某次发布：`JCODE_EFFORT_TAG=effort-v1.11.8.1 bash install_effort.sh`（换成所需标签）。`-dev` 是刻意保留的分支版本标记，`git_tag` 和 `git_hash` 标识具体构建。不要用上游更新命令安装这个分支。

## 手动下载

从同一 Release 下载对应的压缩包和 `SHA256SUMS`。先核对校验值，再解压到 PATH 中的一个目录。macOS 包采用临时签名，不是 Apple 公证版本。Linux 构建环境为 Ubuntu 24.04（glibc）。

| 系统 | CPU | 文件 |
| --- | --- | --- |
| macOS | Apple Silicon | `jcode-macos-aarch64.tar.gz` |
| macOS | Intel | `jcode-macos-x86_64.tar.gz` |
| Linux | ARM64 | `jcode-linux-aarch64.tar.gz` |
| Linux | x86_64 | `jcode-linux-x86_64.tar.gz` |
| Windows | x64 | `jcode-windows-x86_64.zip` |

Windows PowerShell 示例，两个文件放在同一目录：

```powershell
$file = 'jcode-windows-x86_64.zip'
$hash = (Get-FileHash $file -Algorithm SHA256).Hash
if (-not (Select-String -Path SHA256SUMS -Pattern "^$hash  jcode-windows-x86_64\.zip$" -Quiet)) { throw 'SHA256 mismatch' }
Expand-Archive -LiteralPath $file -DestinationPath .\jcode-effort
.\jcode-effort\jcode.exe --no-update version --json
```

## 在兼容网关开启推理等级

在本机 `~/.jcode/config.toml` 已有的 `[providers.<名称>]` 中为对应模型设置 `reasoning`。使用完整 ID，包括网关前缀。例如：

```toml
[providers.gateway]
type = "openai-compatible"
base_url = "https://gateway.example.test/v1" # 换成实际接口地址
api_key_env = "GATEWAY_API_KEY"
models = [
  { id = "google/gemini-next", reasoning = true, reasoning_effort = "medium" },
  { id = "x/grok-4.6", reasoning = true },
  { id = "vendor/custom-model", reasoning = false },
]
```

切换到目标模型后，输入 `/effort` 查看档位，使用 `/effort high` 调整。兼容路由在 `/model` 中保持单行，不为每个档位重复列出模型。模型级 `reasoning` 优先于提供商 `supports_reasoning_effort`。未配置时保留已有的模型名称推断，`disable_reasoning_heuristics = true` 可关闭名称推断。`reasoning_effort` 设置默认等级，不等同于声明推理能力。

网关必须实际接受并转发 `reasoning_effort`，并非每个模型都接受所有档位。此配置不改变原生 Claude、Gemini、Grok 等协议，也不会把本机配置应用到 SSH 远端主机。

## 维护者发布

将改动推送到 `fix/reasoning-effort-master` 并验证测试，在该提交创建一个未使用过的 `effort-v*` 标签，单独推送标签。`.github/workflows/effort-release.yml` 会核验分支归属，构建并检查五个平台的版本信息，全部成功才会发布新的 Latest Release 及 `SHA256SUMS`。不要使用上游 `v*` 标签。
