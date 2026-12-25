# agy-codex-collab

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](./LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20Linux%20%7C%20macOS-brightgreen.svg)](#installation)

> **English** | [简体中文](./README.zh-CN.md)

**Antigravity (`哈吉米`) x Codex CLI (`龙龙`) Collaborative Engineering Skill** — a cross-platform, stack-agnostic playbook that turns Antigravity into an active engineering lead orchestrating Codex CLI for pre-plan reconnaissance, autonomous implementation, multi-turn builder follow-ups, long-horizon supervision, and independent read-only audits.

## Why This Skill?

- **Proactive Codex-First & Cache-Aware Reuse (`哈吉米 <-> 龙龙`)**: Engages Codex early for pre-plan codebase reconnaissance, delegates cohesive implementation/test batches by default, reuses active `builder` threads via explicit `--resume <session_id>` (pinning original model & reasoning from the Session Registry to preserve prompt cache hit rate), attaches UI screenshots via `--image`, and cross-checks diffs with `--review`.
- **Difficulty-Based Model & Reasoning Routing**: Routes across the three-model pool (**`gpt-6.3-astra`** default for `builder` at `medium` reasoning and `auditor` at `high` reasoning, **`gpt-6.2-sol`** optional `builder` override, and **`gpt-6.2-astra`** for lightweight/routine audits and fast recon) with reasoning effort ranging from **`medium` (floor)** to **`max` (ceiling)** (`medium`, `high`, `xhigh`, `max`).
- **Crystal-Clear Role Separation**: Explicit ownership, RACI decision rights, and hard boundaries between **Antigravity (Lead & Orchestrator)**, **Codex Builder (`workspace-write` / optional `danger-full-access`)**, and **Codex Independent Auditor (fresh `read-only` / `review` only)**.
- **Long-Horizon Adaptive Supervision (`60s–3600s`)**: Tiered scheduled check-ins from 1 minute up to 60 minutes with reactive early wakeup (`TimerCondition`) — zero latency wasted when jobs finish early, zero busy-polling during massive builds or audits.
- **Cross-Platform Parity (`Windows`, `Linux`, `macOS`)**: Feature-identical PowerShell (`dispatch-codex.ps1`, compatible with Windows PowerShell 5.1 and PowerShell 7+) and Bash 3.2+ (`dispatch-codex.sh`, designed for macOS BSD and Linux GNU utilities) helpers with UTF-8 (no BOM) prompt forwarding and caller-relative path resolution.

## Collaboration Architecture

```mermaid
flowchart LR
    U[User] --> AGY[Antigravity / 哈吉米\nLead, Architect & Verifier]
    AGY -->|Pre-plan Recon / Diff Review\ngpt-6.3-astra default · gpt-6.2-astra fast · read-only| AUD[Codex Auditor / 龙龙\n-s read-only]
    AUD -->|Evidence Report\nfile:line + severity| AGY
    AGY -->|Cohesive Batch / Resume / Image\ngpt-6.3-astra (medium) · workspace-write| BLD[Codex Builder / 龙龙\nexec / resume / --worktree]
    BLD -->|Changed Files + Tests + Local Commit| AGY
    AGY -->|Visual UI Inspection + Final Sign-off| U
```

## Prerequisites

- [Antigravity](https://antigravity.google/) CLI or IDE
- [Codex CLI](https://github.com/openai/codex) (`codex` available on `PATH`)
- `git`
- Windows: PowerShell 7+ (`pwsh`) or Windows PowerShell 5.1 (`powershell.exe`); Linux / macOS: Bash 3.2+

## Installation

### Global Skill Installation (Recommended)

Clone directly into Antigravity's global skills directory (`~/.gemini/config/skills/agy-codex-collab`) so it is automatically discovered in every workspace and easy to update via `git pull`:

**Windows (PowerShell):**
```powershell
New-Item -ItemType Directory -Force "$HOME\.gemini\config\skills" | Out-Null
git clone https://github.com/Cans518/agy-codex-collab.git "$HOME\.gemini\config\skills\agy-codex-collab"
```

**Linux / macOS (Bash / Zsh):**
```bash
mkdir -p "$HOME/.gemini/config/skills"
git clone https://github.com/Cans518/agy-codex-collab.git "$HOME/.gemini/config/skills/agy-codex-collab"
chmod +x "$HOME/.gemini/config/skills/agy-codex-collab/scripts/dispatch-codex.sh"
```

### Workspace-Scoped Installation

To share the skill inside a single project repository, clone or add it under `.agents/skills/agy-codex-collab`.

### Updating

**Windows (PowerShell):**
```powershell
git -C "$HOME\.gemini\config\skills\agy-codex-collab" pull --ff-only
```

**Linux / macOS:**
```bash
git -C "$HOME/.gemini/config/skills/agy-codex-collab" pull --ff-only
```

## Dispatch Helper Usage

Both `scripts/dispatch-codex.ps1` and `scripts/dispatch-codex.sh` share identical capabilities. Relative prompt/output paths resolve against the caller's current directory before switching into `WorkDir`; always place audit/review prompts and reports in an **external** scratch directory outside the target repository.

### Windows (`dispatch-codex.ps1`)
> On Windows PowerShell 5.1, replace `pwsh -NoProfile` with `powershell.exe -NoProfile -ExecutionPolicy Bypass`.

```powershell
# 1. Run a cohesive builder batch (default: gpt-6.3-astra, reasoning=medium, sandbox=workspace-write)
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role builder -PromptFile "$env:TEMP\agy-scratch\batch1.txt" -WorkDir D:\path\to\repo

# 2. Run an independent read-only audit (default: gpt-6.3-astra, reasoning=xhigh, external report; pass -Model gpt-6.2-astra for lightweight checks)
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role auditor -Reasoning xhigh -PromptFile "$env:TEMP\agy-scratch\audit.txt" -WorkDir D:\path\to\repo -OutputFile "$env:TEMP\agy-scratch\audit.md"

# 3. Resume an active builder session by explicit session_id with a UI screenshot (pin original model & reasoning from Session Registry for deterministic cache hits)
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role builder -Resume <session_id> -Model gpt-6.3-astra -Reasoning medium -PromptFile "$env:TEMP\agy-scratch\fix-ui.txt" -WorkDir D:\path\to\repo -Image "$env:TEMP\agy-scratch\ui-bug.png"

# 4. Run a read-only diff review against main (or standalone custom checklist via -PromptFile)
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role auditor -Review -Base main -Reasoning high -WorkDir D:\path\to\repo -OutputFile "$env:TEMP\agy-scratch\review.md"

# 5. Validate resolved arguments without executing Codex
pwsh -NoProfile -File scripts/dispatch-codex.ps1 -Role builder -PromptFile "$env:TEMP\agy-scratch\batch1.txt" -WorkDir D:\path\to\repo -DryRun
```

### Linux / macOS (`dispatch-codex.sh`)
```bash
# 1. Run a cohesive builder batch (default: gpt-6.3-astra, reasoning=medium, sandbox=workspace-write)
bash scripts/dispatch-codex.sh --role builder --prompt /tmp/agy-scratch/batch1.txt --workdir /path/to/repo

# 2. Run an independent read-only audit (default: gpt-6.3-astra, reasoning=xhigh, external report; pass --model gpt-6.2-astra for lightweight checks)
bash scripts/dispatch-codex.sh --role auditor --reasoning xhigh --prompt /tmp/agy-scratch/audit.txt --workdir /path/to/repo --output /tmp/agy-scratch/audit.md

# 3. Resume an active builder session by explicit session_id with a UI screenshot (pin original model & reasoning from Session Registry for deterministic cache hits)
bash scripts/dispatch-codex.sh --role builder --resume <session_id> --model gpt-6.3-astra --reasoning medium --prompt /tmp/agy-scratch/fix-ui.txt --workdir /path/to/repo --image /tmp/agy-scratch/ui-bug.png

# 4. Run a read-only diff review against main (or standalone custom checklist via --prompt)
bash scripts/dispatch-codex.sh --role auditor --review --base main --reasoning high --workdir /path/to/repo --output /tmp/agy-scratch/review.md

# 5. Validate resolved arguments without executing Codex
bash scripts/dispatch-codex.sh --role builder --prompt /tmp/agy-scratch/batch1.txt --workdir /path/to/repo --dry-run
```

## Configuration (Optional Environment Variables)

By default (for new `exec` and `review` runs), `builder` uses `gpt-6.3-astra` with reasoning `medium` and `auditor` uses `gpt-6.3-astra` with reasoning `high` (with `gpt-6.2-sol` / `gpt-6.2-astra` available via `--model` or role env overrides; reasoning validated in `medium|high|xhigh|max`). Pass `default` to `--model` / `AGY_CODEX_MODEL` if you want to omit `-m` and inherit `~/.codex/config.toml`. In `--resume` mode, pin the original session's `--model` and `--reasoning` from your Session Registry for deterministic cache hits across all Codex CLI versions; if omitted, both scripts leave `-m` and `-c model_reasoning_effort=...` unset (ignoring `AGY_CODEX_*` fallbacks) rather than injecting default overrides.

| Variable | Purpose | Default |
| --- | --- | --- |
| `AGY_CODEX_BUILDER_MODEL` | Model override for `builder` role | `gpt-6.3-astra` |
| `AGY_CODEX_AUDITOR_MODEL` | Model override for `auditor` role | `gpt-6.3-astra` |
| `AGY_CODEX_MODEL` | Global fallback model for both roles (use `default` to omit `-m`) | Role default above |
| `AGY_CODEX_REASONING` | Reasoning effort (`medium`, `high`, `xhigh`, `max`) | `medium` (`builder`) / `high` (`auditor`) |
| `AGY_CODEX_BUILDER_SANDBOX` | Builder sandbox (`workspace-write`, `danger-full-access`, `read-only`) | `workspace-write` |
| `AGY_CODEX_BIN` | Custom Codex CLI binary path | `codex` |

## Repository Structure

```text
agy-codex-collab/
├── SKILL.md                                    # Core Antigravity skill entrypoint
├── references/
│   ├── supervision-and-interaction.md          # Persona, difficulty routing & 60s-3600s supervision
│   ├── prompt-templates.md                     # Templates A-I (Build, Audit, Recon, Resume, Review, Debug)
│   └── quality-gates-and-ops.md                # Quality gates, visual audit, sandbox & cross-OS ops
├── scripts/
│   ├── dispatch-codex.ps1                      # Windows dispatcher (PowerShell 5.1 & 7+)
│   ├── dispatch-codex.sh                       # Linux / macOS dispatcher (Bash 3.2+ portable)
│   └── test-dispatch.ps1                       # Windows smoke test suite (PS 5.1 & PS 7+)
├── LICENSE                                     # Apache License 2.0
├── NOTICE                                      # Apache-2.0 attribution notice
├── README.md                                   # English documentation
├── README.zh-CN.md                             # Simplified Chinese documentation
├── CONTRIBUTING.md                             # Contribution guidelines
├── CHANGELOG.md                                # Version history
└── SECURITY.md                                 # Security & sandbox policy
```

## Verification (Windows)

```powershell
# PowerShell 7+
pwsh -NoProfile -File scripts/test-dispatch.ps1

# Windows PowerShell 5.1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/test-dispatch.ps1
```

## License

Licensed under the [Apache License, Version 2.0](./LICENSE). See [NOTICE](./NOTICE) for attribution details.
