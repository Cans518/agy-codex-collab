# Contributing to `agy-codex-collab`

Thank you for helping improve `agy-codex-collab`!

## Guidelines

1. **Preserve Progressive Disclosure**: Keep `SKILL.md` concise and actionable. Place deep reference material, long checklists, and extended templates under `references/`.
2. **Maintain Cross-Platform Parity**:
   - Any feature or flag added to `scripts/dispatch-codex.ps1` must have an equivalent flag in `scripts/dispatch-codex.sh` (and vice versa).
   - Keep `scripts/dispatch-codex.ps1` strictly ASCII-only and compatible with both Windows PowerShell 5.1 and PowerShell 7+ (`pwsh`).
   - Keep `scripts/dispatch-codex.sh` portable across Bash 3.2+ (macOS default) and GNU Bash (Linux) with LF line endings; avoid GNU-only flags such as `readlink -f`.
3. **Never Hardcode Private Models or Credentials**: Respect `~/.codex/config.toml` defaults and environment overrides (`AGY_CODEX_*`).
4. **Verify Before Opening a PR**:
   - On Windows, run `pwsh -NoProfile -File scripts/test-dispatch.ps1`.
   - On Linux/macOS, run `bash -n scripts/dispatch-codex.sh` and `--dry-run` checks.
   - Ensure `git status` is clean and no temporary prompt files or logs are staged.

## Commit Convention

Use [Conventional Commits](https://www.conventionalcommits.org/):
- `feat:` new skill capability or script flag
- `fix:` bug fix in scripts, templates, or guardrails
- `docs:` documentation or playbook improvements
- `chore:` repository hygiene, CI, or metadata updates

## License

By contributing, you agree that your contributions will be licensed under the [Apache License 2.0](./LICENSE).
