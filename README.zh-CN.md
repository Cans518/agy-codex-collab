# agy-codex-collab

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](./LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20Linux%20%7C%20macOS-brightgreen.svg)](#安装方式)

> [English](./README.md) | **简体中文**

**Antigravity（哈吉米）× Codex CLI（龙龙）协同工程 Skill** —— 一套跨平台（Windows / Linux / macOS）、架构无关的协作规范，让 Antigravity 以技术负责人（Lead & Orchestrator）的身份主动编排 Codex CLI，完成规划前侦察、批量实现、多轮会话续接、长周期构建监控与独立只读审计。

## 核心特性

- **更主动的 Codex 协同交互与高缓存命中复用（哈吉米 ↔ 龙龙）**：Antigravity 与 Codex 协作时自称 **哈吉米**、称呼 Codex 为 **龙龙**；默认采用 Codex-First 协作模式 —— 规划前主动发起只读代码库侦察、实现/测试默认委派给 Builder、遇到局部缺陷/视觉审查/同模块连续子批次时通过显式 `--resume <session_id>` 复用活跃 Builder 会话（按 Session Registry 锁定原会话模型与思考强度以维持 Prompt Cache 高命中率）并支持 `--image` 截图反馈，交付前自动发起 `--review` 只读 diff 交叉审查。
- **按任务难度动态路由模型与思考强度**：基于三模型池进行动态路由 —— **`gpt-6.3-astra`**（Builder 默认搭配 `medium`、Auditor 默认搭配 `high`，及高难/极难任务）、**`gpt-6.2-sol`**（Builder 备选覆盖）与 **`gpt-6.2-astra`**（轻量/常规审计与快速侦察备选），思考强度默认下限 **`medium`**、上限 **`max`**（支持 `medium` / `high` / `xhigh` / `max`）。
- **清晰的职责边界与 RACI 决策矩阵**：明确划分 **Antigravity（产品/架构/编排/视觉验收/发布审批）**、**Codex Builder（实现/测试/构建/本地原子提交）** 与 **Codex Auditor（仅限全新 `read-only` / `review` 独立审计与侦察）** 的归属与硬性红线，并内置冲突仲裁机制。
- **更长范围的自适应定时巡检（`60s–3600s`）**：覆盖 1 分钟至 60 分钟四档监控窗口，配合 `TimerCondition` 事件提前唤醒 —— 任务提前完成或失败时零等待延迟，大型编译、迁移或全仓审计期间避免高频轮询干扰。
- **Windows / Linux / macOS 跨平台脚本一致能力**：`scripts/dispatch-codex.ps1`（兼容 Windows PowerShell 5.1 与 PowerShell 7+，支持 UTF-8 无 BOM 文本转发、调用方相对路径解析与引号参数透传）与 `scripts/dispatch-codex.sh`（Bash 3.2+，兼容 macOS BSD 与 Linux GNU 工具链）保持完整参数对等。

## 协作架构

```mermaid
flowchart LR
    U[用户] --> AGY[Antigravity / 哈吉米\n规划 / 架构 / 编排 / 视觉验收]
    AGY -->|规划前侦察 / 交付前 Diff 审查\n默认 gpt-6.3-astra · 轻量 gpt-6.2-astra · read-only| AUD[Codex Auditor / 龙龙\n-s read-only]
    AUD -->|带 file:line 的证据报告| AGY
    AGY -->|内聚批次 / 多轮 Resume / 截图反馈\ngpt-6.3-astra (medium) · workspace-write| BLD[Codex Builder / 龙龙\nexec / resume / --worktree]
    BLD -->|代码改动 + 测试结果 + 本地提交| AGY
    AGY -->|视觉验收 + 终审汇报| U
```

## 环境依赖

- [Antigravity](https://antigravity.google/) CLI 或 IDE
- [Codex CLI](https://github.com/openai/codex)（`codex` 已加入 `PATH`）
- `git`
- Windows：PowerShell 7+（`pwsh`）或 Windows PowerShell 5.1（`powershell.exe`）；Linux / macOS：Bash 3.2+

## 安装方式

### 全局安装（推荐）

直接克隆到 Antigravity 全局 Skill 目录（`~/.gemini/config/skills/agy-codex-collab`），所有项目自动发现，且后续可直接 `git pull` 更新：

**Windows (PowerShell)：**
```powershell
New-Item -ItemType Directory -Force "$HOME\.gemini\config\skills" | Out-Null
git clone https://github.com/Cans518/agy-codex-collab.git "$HOME\.gemini\config\skills\agy-codex-collab"
```

**Linux / macOS (Bash / Zsh)：**
```bash
mkdir -p "$HOME/.gemini/config/skills"
git clone https://github.com/Cans518/agy-codex-collab.git "$HOME/.gemini/config/skills/agy-codex-collab"
chmod +x "$HOME/.gemini/config/skills/agy-codex-collab/scripts/dispatch-codex.sh"
```

### 工作区级安装

如需在单个代码仓库内随团队共享，可将其克隆或添加到项目的 `.agents/skills/agy-codex-collab` 目录下。

### 更新本地安装

**Windows (PowerShell)：**
```powershell
git -C "$HOME\.gemini\config\skills\agy-codex-collab" pull --ff-only
```

**Linux / macOS：**
```bash
git -C "$HOME/.gemini/config/skills/agy-codex-collab" pull --ff-only
```

## 调度脚本常用示例

相对路径会先基于调用方当前工作目录解析为绝对路径，再切换至 `WorkDir`；审计提示词与输出报告请始终存放在目标仓库**外部**的临时目录（如 `$env:TEMP\agy-scratch` 或 `/tmp/agy-scratch`）。

### Windows (`dispatch-codex.ps1`)
> 若使用 Windows PowerShell 5.1，请将下方 `pwsh -NoProfile` 替换为 `powershell.exe -NoProfile -ExecutionPolicy Bypass`。

```powershell
# 1. 派发 Builder 批次（默认 gpt-6.3-astra、reasoning=medium、workspace-write 沙箱）
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role builder -PromptFile "$env:TEMP\agy-scratch\batch1.txt" -WorkDir D:\path\to\repo

# 2. 派发只读 Auditor 审计并将报告输出到仓库外路径（默认 gpt-6.3-astra；轻量检查可传 -Model gpt-6.2-astra）
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role auditor -Reasoning xhigh -PromptFile "$env:TEMP\agy-scratch\audit.txt" -WorkDir D:\path\to\repo -OutputFile "$env:TEMP\agy-scratch\audit.md"

# 3. 通过显式 session_id 续接活跃 Builder 会话并附带 UI 缺陷截图（按 Session Registry 锁定原模型与思考强度以保跨版本缓存命中）
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role builder -Resume <session_id> -Model gpt-6.3-astra -Reasoning medium -PromptFile "$env:TEMP\agy-scratch\fix-ui.txt" -WorkDir D:\path\to\repo -Image "$env:TEMP\agy-scratch\ui-bug.png"

# 4. 针对 main 分支执行只读 Diff 审查（也可单独传 -PromptFile 执行自定义审查清单）
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role auditor -Review -Base main -Reasoning high -WorkDir D:\path\to\repo -OutputFile "$env:TEMP\agy-scratch\review.md"

# 5. Dry-Run 检查最终拼装命令
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role builder -PromptFile "$env:TEMP\agy-scratch\batch1.txt" -WorkDir D:\path\to\repo -DryRun
```

### Linux / macOS (`dispatch-codex.sh`)
```bash
# 1. 派发 Builder 批次（默认 gpt-6.3-astra、reasoning=medium、workspace-write 沙箱）
bash scripts/dispatch-codex.sh --role builder --prompt /tmp/agy-scratch/batch1.txt --workdir /path/to/repo

# 2. 派发只读 Auditor 审计（默认 gpt-6.3-astra；轻量检查可传 --model gpt-6.2-astra）
bash scripts/dispatch-codex.sh --role auditor --reasoning xhigh --prompt /tmp/agy-scratch/audit.txt --workdir /path/to/repo --output /tmp/agy-scratch/audit.md

# 3. 通过显式 session_id 续接活跃 Builder 会话并附带截图（按 Session Registry 锁定原模型与思考强度以保跨版本缓存命中）
bash scripts/dispatch-codex.sh --role builder --resume <session_id> --model gpt-6.3-astra --reasoning medium --prompt /tmp/agy-scratch/fix-ui.txt --workdir /path/to/repo --image /tmp/agy-scratch/ui-bug.png

# 4. 执行只读 Diff 审查（也可单独传 --prompt 执行自定义审查清单）
bash scripts/dispatch-codex.sh --role auditor --review --base main --reasoning high --workdir /path/to/repo --output /tmp/agy-scratch/review.md

# 5. Dry-Run 验证
bash scripts/dispatch-codex.sh --role builder --prompt /tmp/agy-scratch/batch1.txt --workdir /path/to/repo --dry-run
```

## 可选环境变量

全新 `exec` / `review` 模式下，默认 `builder` 使用 `gpt-6.3-astra`（思考强度 `medium`）、`auditor` 使用 `gpt-6.3-astra`（思考强度 `high`），均可通过 `--model` / `AGY_CODEX_*` 显式覆盖（例如 `gpt-6.2-sol` 或 `gpt-6.2-astra`），思考强度严格限定在 `medium` / `high` / `xhigh` / `max`；如需省略 `-m` 改用 `~/.codex/config.toml` 默认模型，可显式传入 `--model default` 或设置 `AGY_CODEX_MODEL=default`。而在 `--resume` 模式下，建议显式传入 Session Registry 记录的原会话 `--model` 与 `--reasoning`（跨 Codex CLI 版本均能稳定保缓存）；若省略，脚本也不再盲目套用默认模型或 `AGY_CODEX_*` 兜底环境变量，而是省略 `-m` / `-c` 让新版 CLI 继承原会话配置。

| 环境变量 | 说明 | 默认值 |
| --- | --- | --- |
| `AGY_CODEX_BUILDER_MODEL` | `builder` 角色专用模型 | `gpt-6.3-astra` |
| `AGY_CODEX_AUDITOR_MODEL` | `auditor` 角色专用模型 | `gpt-6.3-astra` |
| `AGY_CODEX_MODEL` | 全局兜底模型（设为 `default` 可省略 `-m`） | 以上各角色默认模型 |
| `AGY_CODEX_REASONING` | 思考强度（`medium`/`high`/`xhigh`/`max`） | `medium`（Builder）/ `high`（Auditor） |
| `AGY_CODEX_BUILDER_SANDBOX` | Builder 沙箱模式（`workspace-write`/`danger-full-access`/`read-only`） | `workspace-write` |
| `AGY_CODEX_BIN` | 自定义 Codex CLI 可执行文件路径 | `codex` |

## Windows 本地冒烟测试

```powershell
# PowerShell 7+
pwsh -NoProfile -File scripts/test-dispatch.ps1

# Windows PowerShell 5.1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/test-dispatch.ps1
```

## 开源协议

本项目基于 [Apache License 2.0](./LICENSE) 开源，详见 [NOTICE](./NOTICE)。
