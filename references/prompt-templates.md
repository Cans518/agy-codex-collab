# Codex Collaboration Prompt Templates (Stack-Agnostic)

Write the selected template to a temporary UTF-8 (no BOM) prompt file **outside** the target repository (e.g., `$env:TEMP\agy-scratch\<task>.txt` on Windows or `/tmp/agy-scratch/<task>.txt` on Linux/macOS) and dispatch it via `scripts/dispatch-codex.ps1` (Windows) or `scripts/dispatch-codex.sh` (Linux / macOS). Delete temporary prompt files once the task closes.

> **Persona Rule**: Antigravity addresses Codex as **`龙龙`** and refers to itself as **`哈吉米`** in every prompt and follow-up.

---

## Template A — Cohesive Implementation or Fix Batch (`builder`)

```markdown
龙龙，我是哈吉米。请你在 `<repoRoot>` 的 `<branch>` 分支（HEAD `<sha>`）执行 **<Batch Title>**。

CONSTRAINTS:
1. **Environment Scope**: Run builds/tests ONLY for target platform(s): `<OS/runtime>`. Do not install unrelated toolchains or modify global machine config.
2. **Protected Invariants**: Preserve public APIs, wire/file/DB schemas, and protected modules: `<list or None>`.
3. **Escalation Rule**: If fulfilling a deliverable requires breaking a protected invariant or changing scope, STOP before making that change and report the exact conflict with `file:line` evidence back to 哈吉米.
4. **Dependency Policy**: Prefer existing or mature permissive open-source libraries over custom reimplementations.
5. **Git Scope & Identity**: Commit verified local work as `<Name> <<email>>`. Do NOT push to remotes, rewrite published history, or delete branches.

OWNED FILE AREA:
- `<list directories/files owned by this batch>`

INPUTS & CONTRACTS:
- Spec / Audit Reference: `<optional path>`
- Read `<key contract/interface files>` first so types, signatures, and invariants match exactly.

DELIVERABLES:
1. **<Area 1>**: <Concrete behavior, target modules, edge cases.>
2. **<Area 2>**: <Concrete behavior, target modules, edge cases.>

VERIFICATION & COMMIT:
1. Add or update focused tests covering every new/fixed behavior and edge case.
2. Run full applicable checks:
   - `<lint / typecheck / static analysis>`
   - `<unit / integration / contract tests>`
   - `<build / smoke / artifact verification>`
3. Remove any temporary logs or scratch files created in the repo, verify `git status` is clean, and commit:
   `git -c user.name="<Name>" -c user.email="<email>" commit -m "<conventional commit message>"`

REQUIRED FINAL SUMMARY FOR 哈吉米:
- Outcome (`DONE` | `PARTIAL` | `BLOCKED`)
- Changed files
- Commands executed with exit codes and test counts
- Key measured metrics
- Commit hash
- Open risks or follow-up items
```

---

## Template B — Multi-Dimensional Read-Only Audit (`auditor`)

```markdown
龙龙，我是哈吉米。请你在 `<repoRoot>` 的 `<branch>` 分支（HEAD `<sha>`）执行一次严格的**只读（READ-ONLY）代码审计**。

STRICT CONSTRAINTS:
- READ-ONLY ONLY: Do NOT modify any repository files.
- <Environment scope, e.g., Do not run unsupported OS builds/commands.>
- <Optional exclusion zone, e.g., Exclude core numerical/cryptographic algorithms in `<paths>` from optimization proposals.>
- Verify every finding directly against source code with exact `file:line` references. Do NOT speculate.

AUDIT SCOPE: `<list directories/modules to inspect>`

DIMENSIONS TO AUDIT:
1. **Correctness & Edge Cases**: logic errors, boundary/empty/Unicode inputs, state & API races, error handling & recovery.
2. **Concurrency, Memory & Resource Lifecycle**: locking/contention, async cancellation & shutdown, leaks (threads, handles, timers, listeners, connections, GPU/memory).
3. **Security & Data Integrity**: input validation, injection/traversal guards, overwrite/atomic-write safety, auth/crypto/session boundaries, secrets/headers/CSP.
4. **Performance Optimization** (respecting any declared exclusion zone): I/O & serialization overhead, unnecessary allocations/copies, caching/batching, query/render/re-render hot paths, bundle/startup footprint.
5. **Build Purity, Hygiene & Compliance**: dependency/packaging hygiene, dead code/assets, and accuracy of open-source notices/credits against actual shipped runtime dependencies.

OUTPUT FORMAT (Markdown):
1. Executive Summary (per-dimension score, release readiness verdict, recommended repair order)
2. Findings by Severity (`Critical`, `High`, `Medium`, `Low`) — each with stable ID (`C1`, `H1`, `M1`, `L1`), dimension tag, exact `file:line`, concrete impact, and exact fix
3. Performance Optimization Matrix (Impact x Effort table with `file:line` and concrete strategy)
4. Hygiene & Compliance Checklist
```

---

## Template C — Architecture, Modularization & Naming Blueprint (`auditor`)

```markdown
龙龙，我是哈吉米。请你在 `<repoRoot>` 的 `<branch>` 分支（HEAD `<sha>`）执行只读的 **Architecture, Modularization, Naming & Code-Standards Audit**。

STRICT CONSTRAINTS:
- READ-ONLY ONLY: Do NOT modify any repository files.
- Respect `DO-NOT-DISTURB` zones (`<protected modules/contracts>`).
- Preserve all external API, wire, storage, and CLI contracts.

DELIVERABLES:
1. **Measured File-Size Inventory & Split Plan**:
   - Measure physical line counts across source trees and identify oversized or multi-responsibility files (e.g., >400 lines).
   - For each split candidate, define cohesive target files (~150–400 lines, avoiding over-fragmentation), single responsibility per file, private interface boundaries, and build/import updates.
2. **Naming & Style Normalization**:
   - Define one concise naming convention per language in use, matching existing idioms.
   - List high-value rename targets and legacy/misleading identifiers or comments with exact `file:line`.
3. **Readability & Maintainability Improvements**:
   - Overly long functions, deep nesting, duplicated helpers, magic constants, include/import bloat, overly dense expressions/templates.
4. **Prioritized Batch Execution Plan**:
   - Group into 2–3 atomic refactoring batches with risk ratings, exact file lists, and mandatory regression verification commands.
```

---

## Template D — Behavior-Preserving Refactoring Batch (`builder`)

```markdown
龙龙，我是哈吉米。请根据 `<blueprint path>` 在 `<repoRoot>` 的 `<branch>` 分支（HEAD `<sha>`）执行 **Refactoring Batch <N> (<Scope>)**。

STRICT RULES:
1. **Behavior Invariance**: Preserve runtime behavior, API/wire contracts, evaluation order in protected modules, and UI layout/cascade order verbatim.
2. **No Weakened Tests**: All existing tests and tolerances must pass unchanged (updating only import paths or renamed internal symbols where needed).
3. **Git Identity**: Commit cleanly locally as `<Name> <<email>>` (do NOT push).

SCOPE:
- Apply every file split, private boundary, rename, and readability improvement specified for Batch <N> in the blueprint.
- Update build configs, imports, and active documentation links.

VERIFICATION & COMMIT:
1. Run all automated verification gates (`<tests, lint, typecheck, build, smoke>`).
2. Remove temporary logs, confirm `git status` is clean, and commit.

Return a before->after file line-count table, verification results with exit codes, and the commit hash to 哈吉米.
```

---

## Template E — Regression / Golden-Oracle Test Suite (`builder`)

```markdown
龙龙，我是哈吉米。请你在 `<repoRoot>` 的 `<branch>` 分支编写并运行 **Comprehensive Automated Regression Suite**。

CONSTRAINTS:
1. Do NOT alter production logic unless a genuine verified bug is discovered (report root cause and exact diff to 哈吉米 first).
2. Enforce strict tolerances matching the project's documented or historical baselines — never loosen tolerances to force a pass.
3. Commit cleanly locally as `<Name> <<email>>` (do NOT push).

SCOPE:
- Cover `<list subsystems, golden fixtures, edge cases, repeatability/determinism checks>`.
- Register the new suite in the project's standard test runner (`<test runner command>`).

Return a per-subsystem table of test cases, assertion counts, tolerances, measured max errors/diffs, total runtime, and the commit hash.
```

---

## Template F — Pre-Plan Read-Only Reconnaissance (`auditor`)

Use **proactively before planning** on unfamiliar or complex codebases.

```markdown
龙龙，我是哈吉米。在定方案前，请先在 `<repoRoot>` 的 `<branch>` 分支（HEAD `<sha>`）帮我做一次快速、**只读（READ-ONLY）的规划前侦察**。

STRICT CONSTRAINTS:
- READ-ONLY ONLY: Do NOT modify any repository files or install dependencies.
- Ground every claim in exact `file:line` references or observed command output.

GOAL UNDER EVALUATION:
- <1–3 sentences describing the planned feature, migration, bug fix, or refactor>

RETURN A CONCISE EVIDENCE REPORT TO 哈吉米:
1. **Architecture & Entry Points**: relevant modules, data flow, and key interfaces (`file:line`).
2. **Blast Radius & Call Sites**: all callers, configs, schemas, docs, and platform-specific branches affected.
3. **Existing Test & Build Surface**: exact build/lint/test commands currently working (or broken) and coverage gaps.
4. **Hidden Risks & Unknowns**: concurrency, cross-platform edge cases, backward-compatibility constraints, or ambiguities 哈吉米 should clarify with the user before implementation.
5. **Suggested Batch Split**: 1–3 cohesive, test-guarded builder batches with file ownership boundaries.
```

---

## Template G — Cache-Aware Multi-Turn Builder Resume / Course-Correction (`resume`)

Dispatch via `-Role builder -Resume <session_id>` (Windows) or `--role builder --resume <session_id>` (Linux / macOS), optionally with `-Image` / `--image` when feeding back UI screenshots.

> **Cache-Preservation Rules**:
> 1. Prefer the explicit `<session_id>` from your Session Registry (never use `last` after any intervening `auditor`/`review` run in the same `WorkDir`).
> 2. **Pin the exact original `-Model` and `-Reasoning`** recorded in your Session Registry (guaranteed deterministic across all Codex CLI versions, avoiding `config.toml` fallback or accidental `high -> medium` prefix drift; if omitted manually, `dispatch-codex.*` leaves `-m`/`-c` unset so modern CLIs inherit rollout state).
> 3. Keep this follow-up **delta-only** — do not re-paste unchanged specs or file contents already loaded in prior turns.

```markdown
龙龙，我是哈吉米，接着我们当前在 `<repoRoot>` 的会话继续处理（无需重复通读未改动文件；若外部有改动我会明确列出）：

WHAT 哈吉米 OBSERVED (DELTA):
- <Concrete test failure, audit finding ID with file:line, visual screenshot defect, or product ruling>
- External edits since last turn (if any): `<None | list exact modified files>`

TARGETED ADJUSTMENTS:
1. <Exact fix, sub-batch deliverable, or clarification needed>
2. <Any updated constraint or trade-off ruling from 哈吉米 / user>

VERIFICATION:
- Re-run `<focused + full applicable checks>`.
- Confirm `git status` is clean (`<amend | new commit | leave unstaged>`).

Return updated changed files, exact check exit codes, and commit SHA.
```

---

## Template H — Standalone Custom Diff Review (`review`)

> **Important Codex CLI Rule**: In `review` mode, custom prompt files (`-PromptFile` / `--prompt`) and built-in diff selectors (`-Uncommitted` / `-Base` / `-Commit`) are **mutually exclusive**. Use Template H **standalone** with `-Role auditor -Review -PromptFile <file>` (without `-Uncommitted`/`-Base`/`-Commit`), or omit `-PromptFile` when using `-Uncommitted`, `-Base <branch>`, or `-Commit <sha> [-Title <title>]`.

```markdown
龙龙，我是哈吉米。请对 `<repoRoot>` 当前改动（例如 `git diff <base>..HEAD` 或未提交变更）执行严格只读审查：

CHECKLIST:
1. **Correctness & Edge Cases**: off-by-one, null/empty/Unicode handling, error propagation, state cleanup.
2. **Contract & Invariant Preservation**: breaking API/CLI/schema/behavior changes, weakened assertions/tests.
3. **Cross-Platform & Security**: OS/shell portability (Windows/Linux/macOS), path resolution, quoting, injection/secret leaks.
4. **Minimalism & Hygiene**: unintended diffs, dead code, leftover scratch files, doc/script drift.

Report only verified issues with severity (`Critical`/`High`/`Medium`/`Low`), exact `file:line`, impact, and minimal fix. If no blocking issues remain, state `APPROVED` with any minor non-blocking notes.
```

---

## Template I — Hypothesis-Driven Root-Cause Investigation (`auditor`)

Use before dispatching a bug-fix builder when the root cause is uncertain.

```markdown
龙龙，我是哈吉米。请你在 `<repoRoot>` 的 `<branch>` 分支（HEAD `<sha>`）执行一次**只读根因排查（Root-Cause Investigation）**。

STRICT CONSTRAINTS:
- READ-ONLY ONLY: Do NOT edit repository files. (You may run safe read-only diagnostics or existing tests.)

SYMPTOM & REPRO:
- <Observed failure, stack trace, or reproduction command>

DELIVERABLES FOR 哈吉米:
1. **Verified Root Cause**: exact mechanism and `file:line` chain explaining the symptom.
2. **Eliminated Hypotheses**: plausible causes checked and ruled out with evidence.
3. **Minimal Safe Fix Plan**: exact files to change, invariant/regression risks, and the regression test that will fail before the fix and pass after.
```
