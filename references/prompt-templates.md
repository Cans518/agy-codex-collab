# Codex Collaboration Prompt Templates (Stack-Agnostic)

Write the selected template to a temporary UTF-8 prompt file (e.g., `<scratchDir>/<task>.txt`) and dispatch it via `scripts/dispatch-codex.ps1` (Windows) or `scripts/dispatch-codex.sh` (macOS/Linux).

---

## Template A — Cohesive Implementation or Fix Batch (`builder`)

```markdown
You are executing **<Batch Title>** in `<repoRoot>` on branch `<branch>` (HEAD `<sha>`).

CONSTRAINTS:
1. **Environment Scope**: <e.g., Run builds/tests ONLY for target platform(s): ...; do not install unrelated toolchains.>
2. **Protected Invariants**: <e.g., Preserve public APIs, wire/file/DB schemas, and protected modules: ...>
3. **Dependency Policy**: Prefer existing or mature permissive open-source libraries over custom reimplementations.
4. **Git Identity**: Commit verified work as `<Name> <<email>>`.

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

Return a concise summary of changes, test counts, key measured metrics, and the commit hash.
```

---

## Template B — Multi-Dimensional Read-Only Audit (`auditor`)

```markdown
You are conducting a rigorous, READ-ONLY codebase audit of `<repoRoot>` on branch `<branch>` (HEAD `<sha>`).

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
3. Performance Optimization Matrix (Impact × Effort table with `file:line` and concrete strategy)
4. Hygiene & Compliance Checklist
```

---

## Template C — Architecture, Modularization & Naming Blueprint (`auditor`)

```markdown
You are conducting a READ-ONLY **Architecture, Modularization, Naming & Code-Standards Audit** of `<repoRoot>` on branch `<branch>`.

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
You are executing **Refactoring Batch <N> (<Scope>)** from `<blueprint path>` in `<repoRoot>` on branch `<branch>` (HEAD `<sha>`).

STRICT RULES:
1. **Behavior Invariance**: Preserve runtime behavior, API/wire contracts, evaluation order in protected modules, and UI layout/cascade order verbatim.
2. **No Weakened Tests**: All existing tests and tolerances must pass unchanged (updating only import paths or renamed internal symbols where needed).
3. **Git Identity**: Commit cleanly as `<Name> <<email>>`.

SCOPE:
- Apply every file split, private boundary, rename, and readability improvement specified for Batch <N> in the blueprint.
- Update build configs, imports, and active documentation links.

VERIFICATION & COMMIT:
1. Run all automated verification gates (`<tests, lint, typecheck, build, smoke>`).
2. Remove temporary logs, confirm `git status` is clean, and commit.

Return a before→after file line-count table, verification results, and the commit hash.
```

---

## Template E — Regression / Golden-Oracle Test Suite (`builder`)

```markdown
You are authoring and running a **Comprehensive Automated Regression Suite** in `<repoRoot>` on branch `<branch>`.

CONSTRAINTS:
1. Do NOT alter production logic unless a genuine verified bug is discovered (report root cause and exact diff first).
2. Enforce strict tolerances matching the project's documented or historical baselines — never loosen tolerances to force a pass.
3. Commit cleanly as `<Name> <<email>>`.

SCOPE:
- Cover `<list subsystems, golden fixtures, edge cases, repeatability/determinism checks>`.
- Register the new suite in the project's standard test runner (`<test runner command>`).

Return a per-subsystem table of test cases, assertion counts, tolerances, measured max errors/diffs, total runtime, and the commit hash.
```
