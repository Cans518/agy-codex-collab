# Security Policy

## Scope & Safe Usage

`agy-codex-collab` orchestrates local CLI invocations of Codex CLI from Antigravity. To stay safe:

1. **Enforced Least-Privilege Sandboxing by Role & Mode**:
   - Fresh `auditor` runs (`exec`) strictly enforce `-s read-only`, and `review` runs are restricted to `auditor`.
   - `--resume` is **rejected** for `auditor` because `codex exec resume` inherits the original thread's permissions and cannot re-enforce `read-only`.
   - `--worktree` is **restricted to new `builder` runs only** because managed worktree creation mutates Git worktree state.
   - New `builder` runs default to `workspace-write`. Only opt into `danger-full-access` in trusted repositories when a build or verification step genuinely requires it.
2. **No Secrets in Scratch Prompt Files**:
   - Never write API tokens, credentials, private keys, or `.env` secrets into prompt files passed to `dispatch-codex.*`.
   - Store scratch prompt files and audit reports outside the target Git repository and delete them once the task finishes.
3. **Human Approval for External Side Effects**:
   - Never grant automated remote `git push`, package publishing, or destructive operations without explicit user confirmation.

## Reporting a Vulnerability

If you discover a security issue (such as shell injection, path traversal, or unintended sandbox escalation in the dispatch scripts), please do **not** open a public issue with exploit details. Instead, report it privately via GitHub Security Advisories on this repository or contact the maintainer directly.
