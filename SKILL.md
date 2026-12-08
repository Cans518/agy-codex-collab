---
name: agy-codex-collab
description: >-
  Architecture- and stack-agnostic playbook for orchestrating collaboration
  between Antigravity and Codex CLI (batched implementation/testing/refactoring
  plus independent read-only audits). Use for multi-phase engineering projects,
  migrations, full-stack or backend feature delivery, UI/visual verification,
  deep codebase audits, or behavior-preserving refactoring in any language or OS.
---

# Antigravity × Codex Collaborative Engineering Playbook

Combine **Antigravity's product judgment, architectural planning, direct UX/output inspection, and orchestration** with **Codex's high-throughput autonomous implementation, testing, and independent read-only auditing**.

## 1. Role Model (Stack- & Model-Agnostic)

| Role | Executor | Default Profile (Overridable) | Owns |
| --- | --- | --- | --- |
| **Lead & Orchestrator** | Antigravity | Active session | Requirements alignment (`ask_question`), specs & interface contracts, batch decomposition, direct inspection of user-facing outputs (rendered UI, CLI UX, docs, API ergonomics), audit triage, and concise reporting. |
| **Builder** | Codex CLI | `gpt-6.2-sol`, `reasoning=high`, `-s danger-full-access` | End-to-end feature delivery, test suites, builds, packaging, audit fix batches, structural refactoring, and atomic commits. |
| **Independent Auditor** | Codex CLI | `gpt-6.2-astra`, `reasoning=high`, `-s read-only` | Unbiased, zero-modification codebase audits (correctness, concurrency/lifecycle, security, performance, compliance/hygiene) and modularization/naming blueprints. |

> Adjust model names or reasoning effort whenever newer models are available or a task is lightweight (`medium` / `low`).

## 2. Default Delegation Boundary

Use Codex as the default execution layer whenever the work can be described by files,
commands, tests, or measurable acceptance criteria. Antigravity should supply product intent,
resolve decisions that change scope, inspect user-facing results, and choose between conflicting
audit findings. Codex should own the mechanical work that follows that decision.

| Work item | Default owner | Handoff result |
| --- | --- | --- |
| Repository reconnaissance, dependency and test discovery | Codex auditor | Evidence report with `file:line`, commands, and unknowns |
| Feature implementation, bug fixes, migrations, and refactors | Codex builder | Changed files, focused tests, full applicable checks, atomic commit |
| Test and regression-suite authoring | Codex builder | Test matrix, assertions, runtime, and commit hash |
| Read-only correctness, security, performance, and architecture review | Codex auditor | Severity-ranked findings with exact locations and fixes |
| Documentation, examples, release notes, and prompt updates | Codex builder | Reviewed diff and link or command validation |
| Rendered UI, visual polish, product wording, and final scope trade-offs | Antigravity | Direct inspection and explicit acceptance decision |

Do not keep implementation, test-writing, or audit work in Antigravity merely because it is
small. Dispatch it when the acceptance criteria are concrete and working-tree ownership is clear.
Keep the prompt bounded to one cohesive outcome, and ask Codex to return evidence rather than a
narrative status update.

Every handoff should include the repository path, branch and commit, environment limits,
protected invariants, owned file area, acceptance checks, and the required output format. If a
task has independent discovery and implementation phases, dispatch the read-only discovery first,
then pass its report to a separate builder run. Never run two write-enabled builders in the same
checkout concurrently.

## 3. Universal Six-Stage Workflow

1. **Align Scope & Lock Invariants**
   - Clarify ambiguous requirements, naming, and non-goals with the user upfront.
   - Record explicit invariants to inject into every Codex prompt:
     - **Environment & OS scope** (e.g., target OS/runtime only — forbid unsolicited cross-OS tool installs or environment probes).
     - **Protected zones** (e.g., wire/API contracts, DB schemas, crypto/file formats, or `DO-NOT-DISTURB` numerical/algorithmic kernels).
     - **Dependency policy** (prefer mature, permissive open-source libraries over reinventing primitives).
     - **Git identity** (commit author/email convention when committing).
2. **Establish a Regression Shield First**
   - Before major migrations, audits, or structural refactors, ensure automated tests (unit, integration, contract, or golden-oracle tests) exist and pass 100%.
   - Use this suite as a non-negotiable gate for every subsequent batch.
3. **Dispatch Cohesive Batches**
   - Bundle **implementation + regression tests + lint/typecheck/build + verification + atomic commit** into one Codex builder run per milestone rather than micro-tasking.
   - Partition large efforts into 2–3 bounded batches along natural module boundaries (e.g., *core/backend* → *integration/host* → *client/UI*).
   - **Working-tree exclusivity**: Never run two write-enabled Codex builders concurrently in the same checkout. Only pair a `-s read-only` auditor with a builder when their file sets do not overlap (or run sequentially on a clean commit for exact `file:line` citations).
   - Launch via [scripts/dispatch-codex.ps1](./scripts/dispatch-codex.ps1) (Windows) or [scripts/dispatch-codex.sh](./scripts/dispatch-codex.sh) (macOS/Linux) using templates from [references/prompt-templates.md](./references/prompt-templates.md).
4. **Supervise Asynchronously (Zero Busy-Polling)**
   - Launch long Codex tasks asynchronously (`WaitMsBeforeAsync: 10000`, `NotificationTimeoutSeconds: 360`).
   - Antigravity must review each active Codex task on a timer. Choose the next review interval from **60–600s** based on task complexity, expected runtime, and the last observed progress. Use shorter intervals for quick fixes, failures, blocked states, or tasks near a deliverable. Use longer intervals for large builds, downloads, migrations, or stable long-running work.
   - After every review, update the next interval yourself. Keep the interval at least 60s unless a completion or failure notification arrives, and never busy-poll in a tight loop. Record the task state, latest useful output, blockers, and the next review time.
   - On timeout notification, check `manage_task(status)` once. If the task is still progressing, arm one new `schedule` timer for the selected **60–600s** interval with `TimerCondition` bound to the task ID, or `"any"` for parallel tasks. If it is blocked, failed, or complete, handle that state immediately instead of scheduling another routine check.
5. **Apply Project-Appropriate Quality Gates**
   Select the gates that fit the project (details in [references/quality-gates-and-ops.md](./references/quality-gates-and-ops.md)):
   - **Always**: Automated test/lint/typecheck/build pass + Independent Read-Only Audit (`auditor`).
   - **UI / Visual Projects**: Antigravity captures real rendered screenshots across key viewports, themes, and states, inspects every image with `read_file`, fixes pixel/layout/focus defects directly, and cleans up temporary capture tools.
   - **Large or Evolving Codebases**: Dedicated read-only Architecture, Modularization & Naming Blueprint audit, executed in test-guarded batches.
   - **Shippable Releases**: Dependency/artifact purity, license/notice compliance, checksums, and clean-environment smoke checks.
6. **Triage, Remediate & Leave Spotless**
   - Prioritize audit findings (`Critical` → `High` → `Medium` → `Low`) and Impact × Effort; fix via cohesive builder batches.
   - Re-run all verification gates without weakening tolerances or skipping checks.
   - Delete temporary prompt files, scratch captures, and transient logs; confirm `git status` is clean.

## 4. Core Guardrails

- **File-piped UTF-8 prompts only**: Always feed long prompts from a UTF-8 file via stdin to avoid shell quoting/escaping corruption across PowerShell and POSIX shells.
- **Keep audited checkouts clean**: Write read-only audit reports to an external scratch path (`-o <report.md>`), never inside the repo unless explicitly archived.
- **Preserve invariants under refactoring**: Never loosen assertions, alter protected math/protocol behavior, or break backward compatibility to make a refactor pass.
- **Verify before claiming**: Base every status update on actual command exits, test counts, and inspected outputs; report concisely with clickable `file:///` links.

## 5. Progressive References

- Architecture-agnostic prompt blueprints (Implementation, Multi-Dimension Audit, Architecture/Naming Blueprint, Refactoring, Regression Suite): [references/prompt-templates.md](./references/prompt-templates.md)
- Quality gates by project type, visual audit playbook, cross-platform ops pitfalls & triage order: [references/quality-gates-and-ops.md](./references/quality-gates-and-ops.md)
- Safe CLI dispatch helpers: [scripts/dispatch-codex.ps1](./scripts/dispatch-codex.ps1) · [scripts/dispatch-codex.sh](./scripts/dispatch-codex.sh)
