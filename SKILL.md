---
name: agy-codex-collab
description: >-
  Cross-platform (Windows, Linux, macOS), stack-agnostic playbook for proactive
  collaboration between Antigravity (哈吉米) and Codex CLI (龙龙). Enforces strict
  role boundaries, difficulty-based model/reasoning routing (gpt-6.2-sol,
  gpt-6.2-astra, and gpt-6.3-astra, medium to max), cache-aware multi-turn session
  reuse (resume) and diff review, long-horizon adaptive supervision (60s-3600s), and
  independent read-only audits. Use proactively for multi-phase engineering,
  feature delivery, debugging, migrations, test authoring, UI/visual
  verification, deep codebase audits, or behavior-preserving refactoring.
---

# Antigravity (哈吉米) x Codex (龙龙) Collaborative Engineering Playbook

Pair **Antigravity's product judgment, architectural authority, direct UX/visual inspection, and orchestration** with **Codex CLI's autonomous implementation, test execution, multi-turn dialogue, and independent read-only auditing** across **Windows, Linux, and macOS**.

## 1. Collaboration Persona & Proactive Codex-First Principle

### Addressing Convention (哈吉米 <-> 龙龙)
- Whenever Antigravity communicates with Codex (in new prompt files, `resume` follow-ups, `review` instructions, or handoff notes), Antigravity **refers to itself as `哈吉米`** and **addresses Codex as `龙龙`**.
- Keep the tone direct, collegial, and evidence-driven (e.g., `龙龙，我是哈吉米……`).

### Proactive Codex-First Operating Bias
Do **not** wait for the user to ask to invoke Codex. Whenever this skill is active and work can be grounded in files, diffs, commands, tests, or concrete acceptance criteria, **proactively engage 龙龙 early and iteratively**:

1. **Pre-Plan Reconnaissance**: Before locking a plan on an unfamiliar or multi-module repository, dispatch a read-only `auditor` run to map architecture, call sites, test commands, and risks.
2. **Default Execution Delegation**: Delegate implementation, bug fixes, migrations, test suites, refactors, and doc/example updates to a `builder` run — do not keep mechanical work inside Antigravity merely because it looks small.
3. **Cache-Aware Multi-Turn Reuse (`resume`)**: Treat 龙龙 as a continuous collaborator, not a one-shot black box. For active `builder` threads, always record the explicit `session_id` (UUID) and proactively reuse it via `resume` for immediate follow-ups, remediation batches, visual-audit fixes (`--image`), escalation rulings, and sequential sub-batches in the same subsystem (see Section 3 for cache-preservation and rotation rules).
4. **Proactive Mid-Flight Supervision**: On each scheduled check, read recent output actively. Detect stalls, loops, scope drift, or toolchain issues early and course-correct instead of waiting passively for failure.
5. **Mandatory Closing Cross-Check (`review` / `auditor`)**: After any non-trivial builder batch — or after 哈吉米 edits UI/docs directly — proactively run a fresh read-only `review` or `auditor` pass to verify the diff before declaring completion.
6. **Channel Selection**: Use file-piped `codex exec` via `scripts/dispatch-codex.*` as the primary engine for bounded batches, sandboxed audits, `resume`, `review`, and `--worktree` isolation. If a `codex` MCP server is also configured in the session, it may be used optionally for quick synchronous consultations, never as a substitute for async batched execution.

## 2. Difficulty-Based Model & Reasoning Routing

By default, dispatch from the three-model pool — **`gpt-6.2-sol`**, **`gpt-6.2-astra`**, and **`gpt-6.3-astra`** — and choose model + reasoning effort dynamically by task difficulty and role. Default reasoning effort spans from **`medium` (floor)** to **`max` (ceiling)** (`medium`, `high`, `xhigh`, `max`).

| Task Difficulty | Typical Workload | Model Selection (Default Pool) | Reasoning Effort |
| --- | --- | --- | --- |
| **Low–Standard (简单/常规)** | Small bug fix, focused doc/test update, cohesive routine build, quick pre-plan recon, fast diff review | `gpt-6.3-astra` (default Builder; `gpt-6.2-sol` optional override) · `gpt-6.2-astra` (lightweight Auditor / fast review) | `medium` (floor; Builder default) |
| **Standard Engineering (中等/标准)** | Multi-file feature batch, regression suite, multi-file refactor, standard module audit | `gpt-6.3-astra` (default Builder & Auditor; `gpt-6.2-sol` / `gpt-6.2-astra` optional override) | `medium`–`high` (Auditor default: `high`) |
| **High Complexity (高难/深水区)** | Cross-module architecture refactor, concurrency/race debugging, multi-dimension security/perf audit | `gpt-6.3-astra` (Builder & Auditor; `gpt-6.2-sol` optional heavy Builder override) | `xhigh` |
| **Critical / Extreme (极难/里程碑)** | Core protocol/crypto/numerical invariants, repo-wide architecture blueprint, release-blocking root-cause or final audit | `gpt-6.3-astra` (Builder & Auditor) | `max` (ceiling) |

> **Overrides & Resume Pinning**: For **new `exec` / `review` runs**, both scripts default to **`gpt-6.3-astra` with reasoning `medium` (`builder`)** and **`gpt-6.3-astra` with reasoning `high` (`auditor`)** (validated strictly in `medium|high|xhigh|max`), overridable via `-Model`/`--model` (e.g., `-Model gpt-6.2-sol` or `-Model gpt-6.2-astra`), `-Reasoning`/`--reasoning`, or `AGY_CODEX_*` env vars (`AGY_CODEX_BUILDER_MODEL`, `AGY_CODEX_AUDITOR_MODEL`, `AGY_CODEX_MODEL`, `AGY_CODEX_REASONING`, `AGY_CODEX_BUILDER_SANDBOX`). For **`resume` runs**, pin the **exact original** `-Model` and `-Reasoning` from your Session Registry so every Codex CLI version preserves the prompt prefix deterministically; if omitted, the scripts avoid injecting default/env overrides and let Codex CLI inherit from the session rollout.

## 3. Cache-Aware Session Reuse (`resume`) Rules

Prompt caching matches an **exact token prefix from token 0** (system prompt, tool schema, previously read files, and prior tool trajectories). Reusing an active `builder` conversation via `codex exec resume` appends only the new turn onto the warm prefix — raising prompt cache hit rates (often ~90%+), cutting TTFT/token cost, and eliminating redundant codebase re-discovery turns.

### Five Mandatory Rules for Cache-Preserving `resume`

1. **Track Explicit `session_id` — Never Blindly Rely on `last`**:
   - Capture every new `builder` thread's UUID from its output (`session id: <uuid>` on stderr, or `thread_id` in `--json` output) and keep a compact **Session Registry** in 哈吉米's working notes (`thread_key -> {session_id, model, reasoning, workdir, branch, scope, last_active_at, turn_count}`).
   - Always pass `-Resume <session_id>` / `--resume <session_id>`. **Never** use `last` if any `auditor`, `review`, or parallel Codex run executed in the same `WorkDir` since the builder's last turn (`--last` picks the newest session in that directory, which would hijack the wrong thread and bust cache).
2. **Lock Model & Reasoning Baseline (Prefix Stability)**:
   - **Never switch models on `resume`**: Prompt cache is strictly model-scoped; switching between any models in the pool (`gpt-6.2-sol` / `gpt-6.2-astra` / `gpt-6.3-astra`) causes an immediate 100% cache miss.
   - **Pin the exact original `-Model` and `-Reasoning` from your Session Registry**: Always pass the resumed session's recorded model and reasoning effort explicitly (do not casually downgrade `high -> medium` on routine follow-ups, and do not rely blindly on omitted flags because some Codex CLI versions reload `~/.codex/config.toml` when `-m`/`-c` are omitted). Only change `-Reasoning` when task difficulty genuinely shifts; if a model switch is required, start a fresh session instead. (When `-Model`/`-Reasoning` are omitted manually, `dispatch-codex.*` leaves `-m`/`-c` unset rather than injecting role/env defaults so modern CLIs can inherit the rollout baseline.)
3. **Send Delta-Only Follow-Up Prompts**:
   - Do **not** re-paste unchanged background specs, architecture summaries, or files that 龙龙 already read in Turn 1. Keep `resume` prompts strictly incremental: new failures, audit finding IDs, attached screenshots (`--image`), updated constraints/rulings, and verification commands.
4. **Reuse While Warm; Rotate Before Context Rot**:
   - Prompt caches use a sliding TTL (typically ~5–30 minutes depending on tier/model). Prioritize `resume` for hot/warm continuations on the **same subsystem and branch**.
   - Rotate to a fresh `builder` session once a thread exceeds **~5–8 substantial build turns**, hits heavy context compaction, or accumulates noisy failed debugging attempts.
5. **Builder-Only Hard Boundary (Security & Independence)**:
   - `resume` is strictly forbidden for `auditor` and `review`. `codex exec resume` inherits the original thread's writable sandbox (cannot enforce `-s read-only`), and reusing a builder's conversation destroys audit independence via confirmation bias.

### Decision Matrix: Reuse (`resume`) vs. Start Fresh (`exec`)

| Situation | Action | Why |
| --- | --- | --- |
| Immediate fix for `PARTIAL` batch, failed test, or post-review findings | **`resume <session_id>`** (same model/reasoning) | Hot KV cache + full knowledge of recent edits & test commands; zero re-read overhead. |
| Visual/UI audit polish loop with screenshots (`--image`) | **`resume <session_id>`** + `--image` | 龙龙 already has component structure and styles in hot cache. |
| Escalation ruling after `BLOCKED` invariant/requirement question | **`resume <session_id>`** | Continues exact in-flight reasoning without re-discovering context. |
| Next cohesive sub-batch in the **same subsystem & branch** within warm TTL | **`resume <session_id>`** | High prefix hit rate across closely coupled implementation phases. |
| Independent code audit, recon, or closing diff review (`auditor` / `review`) | **Fresh `exec` / `review`** (`-s read-only`) | Mandatory security (`read-only`) + zero confirmation bias. |
| Model switch needed (`gpt-6.2-sol` <-> `gpt-6.2-astra` <-> `gpt-6.3-astra`) | **Fresh `exec`** | Prompt cache is per-model; resuming pays full uncached input cost on old history. |
| Unrelated subsystem, switched Git branch, or large external edits | **Fresh `exec`** | Cached file contents are stale/irrelevant and risk stale-line edits. |
| Cold idle session (past TTL) + new scope, >5–8 heavy turns, or derailed loop | **Fresh `exec`** | Prevents context rot, anchoring bias, and uncached token bloat. |

## 4. Explicit Role Boundaries & Decision Rights

### Role Definitions

| Role | Executor | Default Profile | Exclusive Ownership | Hard Boundaries (NEVER Do) |
| --- | --- | --- | --- | --- |
| **Lead & Orchestrator (`哈吉米`)** | Antigravity | Active session | User alignment (`ask_question`), scope & non-goals, architectural trade-offs, interface contracts, difficulty routing & batch planning, visual/UI/UX/copy inspection (`read_file` on screenshots), audit triage & conflict arbitration, final sign-off, remote push/publish (with user consent). | Bulk coding, repetitive test authoring, mechanical multi-file refactors, or claiming to be an "independent" auditor of its own edits. |
| **Recon & Independent Auditor (`龙龙 · Auditor`)** | Codex CLI (`auditor`) | `gpt-6.3-astra` (default; `gpt-6.2-astra` for lightweight/fast recon or reviews), `medium`–`max`, `-s read-only` (fresh `exec` or `review` only) | Zero-modification codebase recon, dependency/test discovery, correctness/concurrency/security/performance/hygiene audits, architecture/naming blueprints, and post-change diff reviews (`review`). | **Zero repository writes.** Never run `--resume` or `--worktree` under `auditor` (always fresh read-only sessions). No speculative claims without `file:line` or command evidence. Never write audit reports inside the repo unless explicitly archived. |
| **Builder (`龙龙 · Builder`)** | Codex CLI (`builder`) | `gpt-6.3-astra` (default, `medium` reasoning; override via `-Model`/`-Reasoning` as needed), `medium`–`max`, `-s workspace-write` (or `danger-full-access` when explicitly required) | End-to-end feature delivery, bug fixes, migrations, regression/unit/integration tests, builds/lint/typecheck, refactoring batches, doc sync, and local atomic commits within approved scope. | Never alter locked invariants/public contracts without escalating. Never weaken assertions or tolerances. Never push to remotes, publish releases, or modify global machine state without explicit approval. |

### Decision Rights Matrix (RACI)

| Activity | Antigravity (`哈吉米`) | Codex Builder (`龙龙`) | Codex Auditor (`龙龙`) |
| --- | --- | --- | --- |
| Requirements, non-goals, user trade-offs | **Accountable & Driver** | Informed | Informed |
| Pre-plan codebase recon & risk discovery | Accountable | — | **Driver** |
| Interface contracts, protected invariants, batch & model plan | **Accountable & Driver** | Consulted | Consulted |
| Code implementation, tests, refactors, build checks | Accountable | **Driver** | — |
| Visual UI / screenshot / UX / copy inspection | **Accountable & Driver** | Fixes issues from report | — |
| Independent code, security, perf & diff review | Accountable (triage) | Informed | **Driver** |
| Local atomic git commit (approved batch) | Accountable | **Driver** | — |
| `git push`, PR creation, GitHub release, destructive ops | **Accountable & Driver** (user-approved) | Forbidden unless explicitly scoped | Forbidden |

### Disagreement & Escalation Protocol

- **Builder hits a broken invariant or missing requirement**: 龙龙 stops before altering protected contracts and reports exact evidence; 哈吉米 decides or asks the user (`ask_question`), then resumes Builder with the ruling.
- **Auditor disputes Builder's implementation**: 哈吉米 inspects the cited `file:line`, arbitrates based on user requirements and severity, and either dispatches a targeted remediation batch or documents why a finding is deferred/rejected.

## 5. Universal Six-Stage Workflow

1. **Align Scope, Recon & Lock Invariants**
   - Clarify ambiguous goals, naming, and non-goals with the user upfront.
   - If the repository is unfamiliar, dispatch a fresh read-only Recon pass first ([Template F](./references/prompt-templates.md#template-f--pre-plan-read-only-reconnaissance-auditor)).
   - Lock explicit invariants for every prompt: **OS/runtime scope**, **protected zones** (wire/API/DB/crypto/math contracts), **dependency policy**, **sandbox level**, and **git identity**.
2. **Establish a Regression Shield First**
   - Before major migrations, audits, or structural refactors, verify automated tests exist and pass 100% ([Template E](./references/prompt-templates.md#template-e--regression--golden-oracle-test-suite-builder)).
   - Treat this suite as a non-negotiable gate for every subsequent batch.
3. **Dispatch Cohesive Batches (Cross-Platform)**
   - Select model (`gpt-6.2-sol` / `gpt-6.2-astra` / `gpt-6.3-astra`) and reasoning (`medium` / `high` / `xhigh` / `max`) from Section 2 based on task difficulty.
   - Bundle **implementation + focused tests + lint/typecheck/build + verification + atomic local commit** into one cohesive builder run per milestone.
   - **Working-tree exclusivity**: Never run two write-enabled builders concurrently in the same checkout. For genuinely independent parallel write tasks, pass `-Worktree` / `--worktree` (new `builder` runs only) so each builder operates in an isolated Git worktree, then integrate sequentially.
   - Launch via OS-appropriate helper:
     - **Windows (PowerShell 7+)**: `pwsh -NoProfile -File <skillDir>/scripts/dispatch-codex.ps1 -Role <builder|auditor> -Reasoning <medium|high|xhigh|max> -PromptFile <utf8-prompt> -WorkDir <repo> [-OutputFile <external-report>]`
     - **Windows (PowerShell 5.1)**: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File <skillDir>/scripts/dispatch-codex.ps1 -Role <builder|auditor> -Reasoning <medium|high|xhigh|max> -PromptFile <utf8-prompt> -WorkDir <repo> [-OutputFile <external-report>]`
     - **Linux / macOS (Bash 3.2+)**: `bash <skillDir>/scripts/dispatch-codex.sh --role <builder|auditor> --reasoning <medium|high|xhigh|max> --prompt <utf8-prompt> --workdir <repo> [--output <external-report>]`
   - Use structured templates from [references/prompt-templates.md](./references/prompt-templates.md) and require an evidence handoff (outcome, changed files, exact commands & exit codes, metrics, commit SHA, open risks).
4. **Supervise Asynchronously on a Long-Horizon Adaptive Schedule (60s–3600s)**
   - Launch long Codex tasks asynchronously (`WaitMsBeforeAsync: 10000`, `NotificationTimeoutSeconds: 600` for normal batches or `1200`–`1800` for heavy builds/audits).
   - Review every active Codex task on a timer selected from **60s–3600s (1–60 minutes)** according to task scale and recent progress (full playbook in [references/supervision-and-interaction.md](./references/supervision-and-interaction.md)):

   | Workload Tier | Check-In Interval | Typical Tasks |
   | --- | --- | --- |
   | **Fast / Reactive** | `60–180s` (1–3 min) | Quick fixes, small reviews, follow-up `resume` turns, blocked/recovering tasks, tasks nearing completion |
   | **Standard Batch** | `180–600s` (3–10 min) | Normal feature delivery, test suites, focused module audits |
   | **Heavy Engineering** | `600–1800s` (10–30 min) | Multi-module refactors, full native/monorepo builds, migrations, deep repo-wide audits |
   | **Long-Horizon Unattended** | `1800–3600s` (30–60 min) | Massive builds, exhaustive benchmarks, large downloads, multi-stage verification pipelines |

   - Always arm `schedule` with `TimerCondition` bound to the background task ID (or `"any"` for parallel tasks). Early completion or failure cancels the timer immediately, so generous intervals waste **zero** completion latency while eliminating noisy polling.
   - On each wakeup, inspect `manage_task(status)` once: record task state, latest useful output, blockers, and next interval. If healthy and steady, back off smoothly within the tier; if two consecutive checks show zero new progress, shorten the interval or intervene (stop, re-scope, and `resume`). Never busy-poll below `60s`.
5. **Apply Project-Appropriate Quality Gates & Cross-Check**
   Select gates matching the project ([references/quality-gates-and-ops.md](./references/quality-gates-and-ops.md)):
   - **Always**: Automated lint/typecheck/test/build pass + Independent Read-Only Audit or Diff Review (`-Review` / `--review`).
   - **UI / Visual Projects**: 哈吉米 captures real rendered screenshots across key viewports, themes, and states, inspects every image with `read_file`, and either fixes minor polish directly or resumes 龙龙 (`builder`) with annotated screenshots via `-Image` / `--image`.
   - **Large or Evolving Codebases**: Dedicated read-only Architecture, Modularization & Naming Blueprint ([Template C](./references/prompt-templates.md#template-c--architecture-modularization--naming-blueprint-auditor)), executed in test-guarded batches ([Template D](./references/prompt-templates.md#template-d--behavior-preserving-refactoring-batch-builder)).
   - **Shippable Releases**: Dependency/artifact purity, license/notice accuracy, checksums, and clean-environment smoke checks.
6. **Triage, Remediate & Leave Spotless**
   - Triage findings (`Critical` -> `High` -> `Medium` -> `Low`) by Impact x Effort; remediate via cohesive builder batches or targeted `resume` turns.
   - Re-run all verification gates without weakening tolerances or skipping checks.
   - Remove temporary prompt files, scratch screenshots, and transient logs; verify `git status` is clean.

## 6. Core Guardrails

- **File-piped UTF-8 prompts only**: Always feed long prompts from a UTF-8 (no BOM) file via stdin through `dispatch-codex.*` so quoting, `$`, backticks, and non-ASCII text survive intact on Windows, Linux, and macOS.
- **No secrets in prompt files**: Never write API keys, tokens, or credentials into temporary prompt files; delete scratch prompts once the batch closes.
- **Keep audited checkouts clean**: Direct audit reports (`-o`) to an external scratch directory outside the repo unless explicitly archived.
- **Preserve invariants under refactoring**: Never loosen assertions, alter protected contracts, or break compatibility to make a check pass.
- **Verify before claiming**: Ground every status update in real exit codes, test counts, commit SHAs, and inspected outputs; link files with clickable `file:///` URLs.

## 7. Progressive References

- **Proactive interaction loops, difficulty routing, `resume`/`review`/`--worktree` recipes & 60s–3600s supervision playbook**: [references/supervision-and-interaction.md](./references/supervision-and-interaction.md)
- **Stack-agnostic prompt templates (Implementation, Audit, Blueprint, Refactor, Regression, Recon, Resume, Diff Review, Root-Cause Debug)**: [references/prompt-templates.md](./references/prompt-templates.md)
- **Quality gates by project type, visual audit playbook, cross-platform ops pitfalls & triage order**: [references/quality-gates-and-ops.md](./references/quality-gates-and-ops.md)
- **Cross-platform dispatch helpers**: [scripts/dispatch-codex.ps1](./scripts/dispatch-codex.ps1) (Windows) · [scripts/dispatch-codex.sh](./scripts/dispatch-codex.sh) (Linux / macOS)
