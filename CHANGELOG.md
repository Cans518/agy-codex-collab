# Changelog

All notable changes to `agy-codex-collab` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0] - 2026-12-11

### Added
- **Cache-Aware Session Reuse (`resume`) Rules**: Added Section 3 in `SKILL.md` and expanded Pattern 3 in `references/supervision-and-interaction.md` and Template G in `references/prompt-templates.md` with explicit `session_id` registry tracking (preventing `--last` collisions after intervening audits/reviews), prefix-stability invariants, delta-only follow-up prompt rules, warm-window & turn-budget rotation thresholds (~5–8 substantial turns), and a Reuse vs. Fresh-Start decision matrix.

### Changed
- **Cache-Safe Resume Handling in Dispatchers**: Updated both `scripts/dispatch-codex.ps1` and `scripts/dispatch-codex.sh` so `--resume` omits `-m` and `-c model_reasoning_effort=...` when not explicitly passed (ignoring `AGY_CODEX_*` fallback overrides instead of silently overwriting a resumed thread's baseline), while documenting Session Registry pinning of original `--model` and `--reasoning` for deterministic cross-version cache preservation.
- **Expanded Smoke Tests**: Extended `scripts/test-dispatch.ps1` (47 assertions across PowerShell 7+ and Windows PowerShell 5.1) to verify resume inheritance, explicit UUID handling, explicit overrides, and rejection of literal `-Reasoning inherit`.

## [1.0.0] - 2026-12-11

### Added
- **Collaboration Persona & Proactive Codex-First Model (`哈吉米 <-> 龙龙`)**: Antigravity addresses Codex as `龙龙` and refers to itself as `哈吉米`, proactively engaging Codex for pre-plan reconnaissance, default implementation delegation, multi-turn builder resumption (`--resume <id|last>`), closing diff reviews (`--review`), visual screenshot feedback (`--image`), and parallel Git worktree isolation (`--worktree`).
- **Difficulty-Based Model & Reasoning Routing**: Defaults strictly to the latest two-model pool (`gpt-6.2-sol` for `builder`, `gpt-6.2-astra` for `auditor`) with reasoning effort validated strictly from `medium` (floor) to `max` (ceiling) (`medium`, `high`, `xhigh`, `max`), plus `AGY_CODEX_*` environment variable overrides.
- **Explicit Role Boundaries & RACI Decision Matrix**: Clear separation between Antigravity (Lead & Orchestrator), Codex Auditor (fresh `read-only` / `review` only — `--resume` and `--worktree` rejected), and Codex Builder (`workspace-write` default, `danger-full-access` opt-in), including hard boundaries and escalation/disagreement protocols.
- **Long-Horizon Adaptive Supervision (`60s–3600s`)**: Tiered check-in windows from 1 minute up to 60 minutes with reactive early wakeup (`TimerCondition`), stall detection, and smooth backoff rules documented in `references/supervision-and-interaction.md`.
- **Cross-Platform Dispatch Parity (`Windows`, `Linux`, `macOS`)**:
  - Upgraded `scripts/dispatch-codex.ps1` (Windows PowerShell 5.1 & PowerShell 7+ compatible, UTF-8 no-BOM text forwarding, caller-relative path and binary resolution before `cd`, safe native quote handling, full Codex CLI contract validation).
  - Upgraded `scripts/dispatch-codex.sh` (Bash 3.2+ designed for macOS BSD and Linux GNU utilities, `CDPATH`/leading-hyphen safe path resolution, identical flag and validation parity with `.ps1`).
  - Added host-aware Windows smoke test suite `scripts/test-dispatch.ps1` covering both `pwsh` and `powershell.exe` (5.1).
- **Expanded Prompt Templates**: Added Pre-Plan Reconnaissance (Template F), Multi-Turn Builder Resume (Template G), Standalone Custom Diff Review (Template H), and Root-Cause Investigation (Template I).
- **Open-Source Release Essentials**: Apache License 2.0 (`LICENSE`, `NOTICE`), bilingual `README.md` / `README.zh-CN.md`, `CONTRIBUTING.md`, `SECURITY.md`, `.gitattributes`, `.gitignore`, and GitHub issue/PR templates.
