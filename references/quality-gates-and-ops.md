# Quality Gates, Visual Audit, Sandbox Hygiene & Cross-Platform Operations

## 1. Selecting Quality Gates by Project Type

Pick only the gates that match the project's architecture:

| Project Type | Mandatory Gates | Optional / Situational Gates |
| --- | --- | --- |
| **Backend / API / Service** | Unit + integration + contract tests, linter/typecheck, read-only security & concurrency audit | Load/latency benchmark, DB migration rollback test |
| **CLI / Library / SDK** | Unit + golden I/O tests, public API surface check, clean-env install test | Cross-version compatibility matrix, doc link check |
| **Web / Desktop / Mobile UI** | Typecheck, component/interaction tests, production build, **Antigravity real-screenshot visual audit** | Accessibility/keyboard-focus audit, bundle-size budget, offline/CSP check |
| **Numerical / Simulation / ML** | Deterministic golden-oracle regression suite (tolerance + repeatability checks), `DO-NOT-DISTURB` kernel guard | Multi-thread bit-reproducibility check, perf profiling outside core math |
| **Packaged Release / Installer** | Clean staging build, dependency/dynamic-link purity check, license/notice verification, checksum manifest, clean-dir smoke run | Install/upgrade/uninstall ownership check |
| **Agent Skill / Scripts / Tooling** | Script syntax & dry-run validation, path/encoding edge-case tests, doc/script parity check, read-only diff review | Fresh-install verification from remote repo |

## 2. Antigravity (`哈吉米`) Real-Screenshot Visual Audit Playbook (UI Projects)

Use whenever layouts, dialogs, themes, typography, or interactive components change:

1. **Test Matrix**:
   - Viewports: minimum supported viewport (e.g., laptop/compact) AND standard wide desktop (plus mobile if responsive).
   - Themes: every supported theme (e.g., Light & Dark) and key accent modes.
   - States: empty/onboarding, loaded/typical, active/loading, validation-error, and every modal/drawer/tab.
2. **Automated Checks Collected Per Capture**:
   - Zero horizontal/vertical unintended root overflow (`scrollWidth <= clientWidth`, `scrollHeight <= clientHeight`).
   - Zero console errors and zero uncaught page errors.
   - Every open modal/popover bounding rectangle fits inside the viewport without clipping.
3. **Human-Eye Review via `read_file` on Every Screenshot**:
   - Adjacent cards/columns align cleanly with no awkward stretched gaps or dead voids.
   - Dialogs fit comfortably at the minimum supported viewport without clipped borders or unnecessary scrollbars.
   - Composite controls (inputs with attached units, icons, or buttons) draw focus rings around the outer wrapper (`:focus-within`) rather than clipping or crossing internal labels.
   - Status titles, subtitles, badges, and empty states agree with each other.
   - Contrast remains crisp in all themes for muted text, unchecked controls, disabled buttons, and overlays.
4. **Feedback Loop to 龙龙 (`builder`)**:
   - For minor CSS/copy polish, 哈吉米 can fix directly and re-capture.
   - For structural UI fixes, resume the active `builder` session with `-Image <external-shot.png>` / `--image <external-shot.png>` so 龙龙 sees the exact visual defect alongside 哈吉米's notes.
5. **Hygiene**:
   - Install temporary browser-automation deps into an isolated ignored temp folder (never pollute `package.json`), use an existing system browser when available, and delete temp capture folders and screenshots once polish is verified.

## 3. Sandbox Selection & Secret Hygiene

| Role / Mode | Enforced / Recommended Sandbox | Rationale |
| --- | --- | --- |
| `auditor` (new `exec` or `review`) | `read-only` (strictly enforced; `--resume` and `--worktree` rejected) | Guarantees zero accidental writes during audits and reviews. |
| `builder` (new `exec`, default) | `workspace-write` | Allows editing repo files and running local tests while containing filesystem writes to the workspace (plus `--add-dir` if needed). |
| `builder` (new `exec`, elevated builds/package installs/network tests) | `danger-full-access` (explicit opt-in via `-Sandbox` / `--sandbox` or `AGY_CODEX_BUILDER_SANDBOX`) | Use only in trusted repositories when `workspace-write` blocks legitimate build/test commands. |
| `builder` (`--resume`) | Inherits original builder thread's sandbox; pin original `-Model`/`-Reasoning` from Session Registry | Keeps security scope intact and preserves exact-prefix prompt cache hit rate across all Codex CLI versions; always prefer explicit `<session_id>` over `last` after intervening audits/reviews. |

**Secret Hygiene Rules**:
- Never place API keys, tokens, passwords, or private `.env` contents inside scratch prompt files.
- Always write scratch prompts and audit reports to an external directory outside the repo (e.g., `$env:TEMP\agy-scratch` or `/tmp/agy-scratch`) and delete them after handoff.
- Confirm `git status` and `git diff` contain zero unintended secret or scratch files before any commit or push.

## 4. Cross-Platform Operational Pitfalls (Windows, Linux, macOS)

### Windows (PowerShell 5.1 & PowerShell 7+)
- **Executable selection**: Use `pwsh -NoProfile -File ...` on PowerShell 7+, or `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ...` on Windows PowerShell 5.1 where the default execution policy blocks unsigned local scripts.
- **UTF-8 stdin text forwarding**: Windows PowerShell 5.1 defaults `$OutputEncoding` to US-ASCII, which silently corrupts non-ASCII/CJK text piped into `codex`. Always use `scripts/dispatch-codex.ps1`, which forces UTF-8 (no BOM) for `$OutputEncoding` and console streams.
- **PowerShell 5.1 compatibility**: Keep `.ps1` helper scripts ASCII-only and avoid PS 7-only operators (`??`, `&&`, `? :`) so both `powershell.exe` and `pwsh` run cleanly.
- **Native argument quoting**: On PowerShell 7+, `dispatch-codex.ps1` uses `$PSNativeCommandArgumentPassing = 'Standard'`; on Windows PowerShell 5.1, it escapes embedded `"` in native arguments so quoted values (such as commit review titles) round-trip cleanly.
- **Caller-relative path resolution**: Relative `-PromptFile`, `-OutputFile`, `-OutputSchema`, `-Image`, `-AddDir`, and path-valued `AGY_CODEX_BIN` values are resolved against the caller's working directory **before** switching into `-WorkDir`.
- **Backticks in regexes**: PowerShell treats `` ` `` as an escape inside `"..."`; use single quotes `'...'` for regexes or `git grep` patterns containing backticks.
- **Locked binaries**: Before rebuilding a desktop/CLI executable, check running processes (`Get-Process`) to avoid linker file-lock errors (`LNK1104`).
- **Hanging preview child processes**: Killing a `cmd.exe` wrapper leaves child servers holding stdout open; terminate the process tree with `taskkill /PID <pid> /T /F` in `finally` before exiting.
- **Renaming the active workspace folder**: Windows blocks renaming a directory held open by the current shell/editor; finish all commits inside the repo first, then give the user a one-line rename command to run from the parent directory.

### Linux (Bash 3.2+ / GNU Toolchain)
- **Prompt quoting**: Always use `scripts/dispatch-codex.sh` (redirects UTF-8 prompt file via stdin) to prevent shell expansion of `$`, `` ` ``, or quotes.
- **Line endings (LF)**: Ensure `.sh` scripts retain LF (`\n`) endings via `.gitattributes` (`*.sh text eol=lf`) so repos cloned or edited on Windows never fail with `/usr/bin/env: 'bash\r': No such file or directory`.
- **`CDPATH` & leading-hyphen safety**: `dispatch-codex.sh` normalizes relative paths, clears `CDPATH`, and uses `--` with `cd`/`dirname`/`basename` so unusual user environments cannot corrupt resolved paths.
- **Background process cleanup**: Kill spawned preview/test servers by process group (`kill -- -"$PGID"`) in a `trap` handler so scripts exit cleanly.
- **Strict mode**: Guard non-interactive scripts with `set -euo pipefail` and check exit codes explicitly.

### macOS (Bash 3.2+ / Zsh / BSD Toolchain)
- **Bash 3.2 & BSD utilities**: macOS ships `/bin/bash` 3.2 and BSD `sed`/`readlink`/`date`/`mktemp`. `scripts/dispatch-codex.sh` is a **Bash 3.2+ dispatcher** (invoke with `bash`, not minimal POSIX `sh`) designed to work with both macOS BSD and Linux GNU utilities without requiring GNU `readlink -f` or Bash 4+ features.
- **Case-insensitive APFS**: Watch for filename case collisions (`README.md` vs `readme.md`) when refactoring files that will also run on case-sensitive Linux filesystems.
- **Locale**: macOS does not always provide `C.UTF-8`; preserve existing `UTF-8` locales (`LANG`/`LC_CTYPE`) rather than forcing `LC_ALL=C.UTF-8`.

### Git Worktrees (All OSes)
- Use `-Worktree` / `--worktree` only for new `builder` runs. After integrating worktree branches, verify and clean up stale worktrees (`git worktree list` / `git worktree prune`).

## 5. Audit Triage & Remediation Priority

1. **Critical & High (Fix Immediately)**: Data loss, silent overwrites, destructive cleanup/uninstall, auth/security/injection flaws, broken builds, or missing legally required license/notice texts.
2. **Medium Correctness / Concurrency / Security**: Race conditions, cross-process locking, unbounded reads, stale-revision handling, input/pointer ownership, and recoverable I/O errors.
3. **High-Impact Performance (Non-Protected Paths)**: Eliminating redundant copies/allocations, moving heavy work off UI/event loops, caching/streaming, narrowing reactive subscriptions, lazy-loading heavy secondary modules, and reusing GPU/render contexts.
4. **Structural Refactoring & Polish (Behind Regression Shield)**: Decomposing oversized files, normalizing naming and first-party comments, removing dead code/assets, and refreshing final release artifacts.
