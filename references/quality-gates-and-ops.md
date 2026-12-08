# Quality Gates, Visual Audit & Cross-Platform Operations

## 1. Selecting Quality Gates by Project Type

Pick only the gates that match the project's architecture:

| Project Type | Mandatory Gates | Optional / Situational Gates |
| --- | --- | --- |
| **Backend / API / Service** | Unit + integration + contract tests, linter/typecheck, read-only security & concurrency audit | Load/latency benchmark, DB migration rollback test |
| **CLI / Library / SDK** | Unit + golden I/O tests, public API surface check, clean-env install test | Cross-version compatibility matrix, doc link check |
| **Web / Desktop / Mobile UI** | Typecheck, component/interaction tests, production build, **Antigravity real-screenshot visual audit** | Accessibility/keyboard-focus audit, bundle-size budget, offline/CSP check |
| **Numerical / Simulation / ML** | Deterministic golden-oracle regression suite (tolerance + repeatability checks), `DO-NOT-DISTURB` kernel guard | Multi-thread bit-reproducibility check, perf profiling outside core math |
| **Packaged Release / Installer** | Clean staging build, dependency/dynamic-link purity check, license/notice verification, checksum manifest, clean-dir smoke run | Install/upgrade/uninstall ownership check |

## 2. Antigravity Real-Screenshot Visual Audit Playbook (UI Projects)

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
4. **Hygiene**:
   - Install temporary browser-automation deps into an isolated ignored temp folder (never pollute `package.json`), use an existing system browser when available, and delete temp capture folders and screenshots once polish is verified.

## 3. Cross-Platform Operational Pitfalls

### Windows / PowerShell
- **Prompt quoting**: Never pass multi-line Markdown inline to CLI tools; always read from a UTF-8 file and pipe via stdin (use `scripts/dispatch-codex.ps1`).
- **Backticks in regexes**: PowerShell treats `` ` `` as an escape inside `"..."`; use single quotes `'...'` for regexes or `git grep` patterns containing backticks.
- **Locked binaries**: Before rebuilding a desktop/CLI executable, check running processes (`Get-Process`) to avoid linker file-lock errors (`LNK1104`).
- **Hanging preview child processes**: Killing a `cmd.exe` wrapper leaves child servers holding stdout open; terminate the process tree with `taskkill /PID <pid> /T /F` in `finally` before `process.exit(0)`.
- **Renaming the active workspace folder**: Windows blocks renaming a directory held open by the current shell/editor; finish all commits inside the repo first, then provide a one-line rename command for the user to run from the parent directory.

### macOS / Linux (POSIX)
- **Prompt quoting**: Use `scripts/dispatch-codex.sh` (pipes UTF-8 file via stdin) to avoid shell expansion of `$`, `` ` ``, or quotes.
- **Background process cleanup**: Kill spawned preview/test servers by process group (`kill -- -$PGID`) in a `trap` handler so scripts exit cleanly.
- **Non-interactive shells**: Guard interactive shell profile side effects and always check exit codes explicitly (`set -euo pipefail`).

## 4. Audit Triage & Remediation Priority

1. **Critical & High (Fix Immediately)**: Data loss, silent overwrites, destructive cleanup/uninstall, auth/security/injection flaws, broken builds, or missing legally required license/notice texts.
2. **Medium Correctness / Concurrency / Security**: Race conditions, cross-process locking, unbounded reads, stale-revision handling, input/pointer ownership, and recoverable I/O errors.
3. **High-Impact Performance (Non-Protected Paths)**: Eliminating redundant copies/allocations, moving heavy work off UI/event loops, caching/streaming, narrowing reactive subscriptions, lazy-loading heavy secondary modules, and reusing GPU/render contexts.
4. **Structural Refactoring & Polish (Behind Regression Shield)**: Decomposing oversized files, normalizing naming and first-party comments, removing dead code/assets, and refreshing final release artifacts.
