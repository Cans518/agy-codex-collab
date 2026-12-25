# Proactive Codex Interaction & Long-Horizon Supervision Playbook

This playbook defines **how Antigravity (`哈吉米`) actively collaborates with Codex CLI (`龙龙`)** across difficulty-routed dispatches, multi-turn builder sessions, parallel worktrees, and long-running engineering tasks (`60s–3600s`).

---

## 1. Persona & Difficulty-Based Routing

### Addressing Convention
- In every prompt, follow-up, and handoff note sent to Codex, Antigravity refers to itself as **`哈吉米`** and addresses Codex as **`龙龙`** (e.g., `龙龙，我是哈吉米……`).

### Model & Reasoning Selection (`gpt-6.2-sol` / `gpt-6.2-astra` / `gpt-6.3-astra`, `medium`–`max`)
- **Default model pool**: three-model pool — **`gpt-6.3-astra`** (default for both `builder` at `medium` reasoning and `auditor` at `high` reasoning, plus high/critical tasks), **`gpt-6.2-sol`** (optional `builder` override via `-Model gpt-6.2-sol`), and **`gpt-6.2-astra`** (lightweight/routine audits, fast recon, or cost-efficient standard checks via `-Model gpt-6.2-astra` / `--model gpt-6.2-astra`).
- **Reasoning floor & ceiling**: never dispatch below **`medium`**; escalate smoothly up to **`max`** based on difficulty:
  - **`medium`** (`builder` default): routine/cohesive feature batches, bug fixes, targeted doc/test updates, quick recon, fast diff reviews.
  - **`high`** (`auditor` default): complex feature batches, regression suites, multi-file refactors, focused module audits.
  - **`xhigh`**: cross-module architectural refactors, concurrency/race root-cause debugging, multi-dimension security/performance audits.
  - **`max`**: critical protocol/crypto/numerical invariants, repo-wide architecture blueprints, release-blocking audits or hard root-cause investigations.
- **Resume baseline pinning**: On `--resume`, always pass the **exact original** `-Model` and `-Reasoning` recorded in your Session Registry so every Codex CLI version preserves the prompt cache prefix (instead of casually downgrading `high -> medium` or risking `config.toml` fallback on omitted flags). Only change `-Reasoning` when difficulty genuinely shifts; if a model switch is required, start a fresh session instead. (If flags are omitted manually, `dispatch-codex.*` avoids injecting role/env defaults so modern CLIs can inherit rollout state.)

---

## 2. Proactive Interaction Patterns

Do not treat 龙龙 as a passive, single-shot code generator. Engage 龙龙 proactively at every inflection point where codebase evidence, execution throughput, or an independent second opinion improves quality.

### Pattern 1 — Pre-Plan Reconnaissance (Consult Before Planning)
- **When**: Unfamiliar repository, large multi-module change, risky migration, or hidden blast radius.
- **Action**: Dispatch a fresh read-only `auditor` run ([Template F](./prompt-templates.md#template-f--pre-plan-read-only-reconnaissance-auditor)) before finalizing the plan (`gpt-6.3-astra` default for complex repos, or `gpt-6.2-astra` / `gpt-6.2-sol` for quick lightweight recon, `medium`–`high`).
- **Payoff**: Prevents 哈吉米 from planning against stale assumptions, missed call sites, or broken build scripts.

### Pattern 2 — Cohesive Builder Batches (Default Execution Path)
- **When**: Any concrete implementation, bug fix, test suite, refactor, or doc update with clear acceptance criteria.
- **Action**: Dispatch a `builder` run ([Template A](./prompt-templates.md#template-a--cohesive-implementation-or-fix-batch-builder)) owning code + tests + checks + atomic local commit (`gpt-6.3-astra` default at `medium` reasoning, escalating to `high`/`xhigh`/`max` by difficulty; `gpt-6.2-sol` optional override).
- **Payoff**: Frees 哈吉米 to focus on architecture, user alignment, and verification rather than line-by-line editing.

### Pattern 3 — Cache-Aware Multi-Turn Builder Session Reuse (`resume`)
- **Why Reuse Matters**: Prompt caching performs exact prefix matching from token 0 (system prompt, tool schema, read files, and prior tool outputs). Resuming a warm `builder` session appends only the incremental delta turn, typically maintaining high cached-input hit rates (~90%+), cutting TTFT and input token spend, and avoiding redundant file-rediscovery turns.
- **When to Reuse (`resume`)**:
  - A `builder` completes with `PARTIAL` coverage, a failed/skipped test, or an unresolved edge case.
  - Post-batch `review` or `auditor` flags targeted fixes in the same subsystem.
  - 哈吉米's visual/UX inspection finds layout, contrast, or copy defects (pass captured screenshots via `-Image` / `--image`).
  - A `BLOCKED` builder receives an escalation ruling from 哈吉米 / the user.
  - The next cohesive sub-batch targets the **same subsystem and branch** while the session is still warm (within sliding cache TTL, typically ~5–30 min) and under the rotation budget (~5–8 substantial build turns).
- **When to Start Fresh (`exec`) Instead**:
  - Any `auditor` or `review` run (**mandatory security & independence rule** — `--resume` is rejected for `auditor` because `codex exec resume` cannot re-enforce `-s read-only`, and sharing builder history creates confirmation bias).
  - A **model switch** is needed (`gpt-6.2-sol` <-> `gpt-6.2-astra` <-> `gpt-6.3-astra`, since prompt cache is per-model).
  - Moving to an **unrelated subsystem**, switching Git branches, or after major external edits that invalidate previously cached file contents.
  - The session is **cold** (idle past TTL) with a new scope, hit heavy compaction / >5–8 substantial turns, or looped on failed debugging dead-ends.
- **Mandatory Session Registry (Avoid `--last` Collisions)**:
  - Capture every new `builder` thread's explicit UUID from stderr (`session id: <uuid>`) or `--json` (`thread_id`) and maintain a concise tracking note:
    ```text
    [Session Registry]
    - feat-auth-api: id=019a... | model=gpt-6.3-astra | reasoning=medium | branch=feat/auth | turns=2 | last_active=14:22 | scope=src/auth/
    ```
  - Always pass `-Resume <session_id>` / `--resume <session_id>`. Only fall back to `last` when strictly **one** builder session exists in `WorkDir` and **zero** intervening `auditor`/`review`/other Codex runs have executed (otherwise `--last` silently resumes the intervening auditor/review thread!).
- **Cache-Preservation Actions** (pin the **exact original** `-Model` and `-Reasoning` from your Session Registry for deterministic cross-version cache hits; send **delta-only** prompts without re-pasting unchanged specs):
  - **Windows (PowerShell 7+)**: `pwsh -NoProfile -File <skillDir>/scripts/dispatch-codex.ps1 -Role builder -Resume <session_id> -Model <orig_model> -Reasoning <orig_reasoning> -PromptFile <external-followup.txt> -WorkDir <repo> [-Image <external-shot.png>]`
  - **Windows (PowerShell 5.1)**: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File <skillDir>/scripts/dispatch-codex.ps1 -Role builder -Resume <session_id> -Model <orig_model> -Reasoning <orig_reasoning> -PromptFile <external-followup.txt> -WorkDir <repo>`
  - **Linux / macOS (Bash 3.2+)**: `bash <skillDir>/scripts/dispatch-codex.sh --role builder --resume <session_id> --model <orig_model> --reasoning <orig_reasoning> --prompt <external-followup.txt> --workdir <repo> [--image <external-shot.png>]`
- **Fallback behavior**: If `-Model` / `-Reasoning` are omitted on manual `resume` invocations, `dispatch-codex.*` omits `-m` / `-c` (ignoring `AGY_CODEX_*` env fallbacks) rather than silently forcing `gpt-6.3-astra` + `medium`. However, pinning the original values from the Session Registry is preferred because older Codex CLI versions reload `~/.codex/config.toml` when those flags are omitted.

### Pattern 4 — Proactive Closing Cross-Check (`review`)
- **When**: Immediately after a builder batch commits, or after 哈吉米 makes direct UI/doc edits.
- **Codex CLI Contract**: `codex exec review` requires **exactly one** review target: `--uncommitted`, `--base <branch>`, `--commit <sha>` (optionally paired with `--title <title>`), **OR** a standalone custom instruction prompt (`--prompt <file>`). Custom prompts and diff selectors are mutually exclusive in Codex CLI, and `--output-schema` is only supported in `exec` and `resume` modes.
- **Action** (always write `-OutputFile` / `--output` to an external scratch path outside the audited repo):
  - **Branch / Uncommitted / Commit Review (Windows)**:
    `pwsh -NoProfile -File <skillDir>/scripts/dispatch-codex.ps1 -Role auditor -Review -Base main -Reasoning high -WorkDir <repo> -OutputFile "$env:TEMP\agy-scratch\review.md"`
  - **Standalone Custom Checklist Review (Windows)**:
    `pwsh -NoProfile -File <skillDir>/scripts/dispatch-codex.ps1 -Role auditor -Review -PromptFile "$env:TEMP\agy-scratch\review-prompt.txt" -Reasoning high -WorkDir <repo> -OutputFile "$env:TEMP\agy-scratch\review.md"`
  - **Linux / macOS (Bash 3.2+)**:
    `bash <skillDir>/scripts/dispatch-codex.sh --role auditor --review --base main --reasoning high --workdir <repo> --output /tmp/agy-scratch/review.md`
- **Payoff**: Catches subtle regressions, dead code, missing edge cases, and contract drift before reporting done to the user.

### Pattern 5 — Parallel Independent Writes via Git Worktrees (`--worktree`)
- **When**: Two or more new `builder` tasks touch completely disjoint subsystems and benefit from parallel throughput.
- **Rule**: `--worktree` is supported **only** for new `builder` runs (never `resume`, `review`, or `auditor`, since worktree creation mutates Git worktree state). Never run two write-enabled builders in the **same** working tree. Once parallel worktree runs complete, 哈吉米 reviews and merges them sequentially onto the target branch and re-runs the full test gate.

### Pattern 6 — Optional MCP Fast Path (Quick Consults Only)
- If a `codex` MCP server is active in the session, 哈吉米 may use it for brief synchronous checks (e.g., sanity-checking an edge case or pinging availability).
- Always keep multi-file builds, long test suites, sandboxed audits, and resumable sessions on the file-piped `dispatch-codex.*` CLI path for full async supervision and zero-quoting-corruption safety.

---

## 3. Long-Horizon Adaptive Supervision (`60s–3600s`)

Background Codex runs can span from 30 seconds to over an hour depending on repo size, compilation, test suites, or deep audits. Supervise them **reactively and adaptively** — never busy-poll.

### Initial Launch Parameters

| Task Scale | `WaitMsBeforeAsync` | Initial `NotificationTimeoutSeconds` | Initial Follow-Up `schedule` Interval |
| --- | --- | --- | --- |
| Quick fix / small review / `resume` turn | `10000` | `180` | `60–180s` (1–3 min) |
| Standard feature / test / module audit | `10000` | `600` | `180–600s` (3–10 min) |
| Large refactor / native build / full suite / repo audit | `10000` | `1200` | `600–1800s` (10–30 min) |
| Massive monorepo build / heavy benchmark / unattended pipeline | `10000` | `1800` | `1800–3600s` (30–60 min) |

### Reactive Early Wakeup Principle

Always bind `schedule` with:
- `TimerCondition: "<taskId>"` for a single active background task, or
- `TimerCondition: "any"` when supervising multiple parallel tasks (e.g., parallel worktree builders or builder + disjoint read-only auditor).

Because a matching task completion or failure message **cancels the timer immediately**, selecting a generous check-in interval (`600s`, `1200s`, `1800s`, or up to `3600s`) adds **zero delay** when a task finishes early, while completely eliminating wasted context turns.

### Adaptive Adjustment Rules

After every scheduled wakeup, call `manage_task(Action="status", TaskId=...)` **once** and decide the next step:

1. **Completed / Failed**: Handle immediately (inspect output/diff, run next gate, or diagnose failure). Do **not** arm another routine timer.
2. **Healthy Forward Progress** (new commands, test progress, compiler output, or file writes since last check):
   - Keep the current interval or step up smoothly toward the upper bound of the workload tier (e.g., `180s -> 300s -> 600s -> 1200s -> 1800s -> 3600s`).
3. **Near Deliverable** (final test suite running, packaging, or writing final report):
   - Shorten to `60–180s` so handoff feels crisp.
4. **Suspected Stall or Loop**:
   - **Check 1 with no new output** (and not obviously compiling/downloading): Shorten next interval to `120–180s`.
   - **Check 2 consecutive with zero new output**, or **clear error loop / scope drift / interactive prompt hang**: Stop the task (`manage_task(kill)`), diagnose the exact blocker, clean up any partial state if needed, tighten constraints, and relaunch or `resume` with explicit guidance.
5. **Hard Floor**: Never arm a routine monitoring timer shorter than **`60s`**.

### Minimal Supervision Log Format (Internal Tracking)

Record one concise line per review so decisions stay grounded:
```text
[Check #N | Task <id>] State: running | Last progress: <last meaningful output> | Blockers: none | Next check: <Ns>
```

---

## 4. Standardized Handoff Contract

### 哈吉米 (Antigravity) -> 龙龙 (Codex) — Minimum Required Input
Every prompt file must specify:
1. Persona opening (`龙龙，我是哈吉米……`)
2. Repository path, branch name, and base `HEAD` SHA
3. Target OS/runtime scope and forbidden actions
4. Protected invariants / `DO-NOT-DISTURB` zones
5. Exact owned files or directories
6. Concrete deliverables and mandatory verification commands
7. Escalation rule (stop and report if a locked invariant conflicts with the task)

### 龙龙 (Codex) -> 哈吉米 (Antigravity) — Required Return Block
Ask every Codex run to end with a compact, evidence-backed summary:
1. **Outcome**: `DONE` | `PARTIAL` | `BLOCKED`
2. **Changed Files** (or `NONE` for read-only runs)
3. **Checks Executed**: exact commands, exit codes, and pass/fail counts
4. **Key Metrics / Evidence**: measured diffs, timings, or `file:line` findings
5. **Commit SHA** (for builder commits) or **Report Path** (for external `-o` outputs)
6. **Open Risks / Questions**: anything needing 哈吉米's decision or follow-up `resume`
