#!/usr/bin/env bash
# Linux & macOS (Bash 3.2+) dispatcher for Antigravity (Hajimi) x Codex CLI (Longlong) collaboration.
# Designed for macOS BSD and Linux GNU userlands without GNU-only flags (e.g., readlink -f) or Bash 4+ features.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  dispatch-codex.sh --role <builder|auditor> --workdir <dir> [options]

Modes (mutually exclusive):
  (default)                      Start a new `codex exec` session (requires --prompt)
  --resume <session_id|last>     Resume an existing builder session (requires --role builder and --prompt)
  --review                       Run read-only `codex exec review` (requires --role auditor and exactly one target)

Review targets (exactly one required with --review):
  --uncommitted                  Review staged, unstaged, and untracked changes
  --base <branch>                Review changes against base branch
  --commit <sha>                 Review changes introduced by a commit (optional: --title <title>)
  --prompt <file>                Standalone custom review instructions piped via stdin

Common options:
  --prompt <file>                UTF-8 prompt file piped via stdin
  --output <file>                Write final agent message to an external path
  --output-schema <file>         JSON Schema file constraining final output (exec & resume modes only)
  --model <name>                 Model override (exec/review defaults: builder=gpt-6.3-astra, auditor=gpt-6.3-astra; gpt-6.2-sol / gpt-6.2-astra available via override; resume inherits original session model unless explicitly set; 'default' omits -m)
  --reasoning <level>            medium|high|xhigh|max (exec/review defaults: builder=medium, auditor=high, overridable via AGY_CODEX_REASONING; resume inherits original session reasoning unless explicitly set)
  --sandbox <mode>               read-only|workspace-write|danger-full-access (env: AGY_CODEX_BUILDER_SANDBOX)
  --profile <name>               Codex config profile (new exec mode only)
  --worktree                     Run in a new managed Git worktree (new builder runs only)
  --add-dir <dir>                Additional writable directory (repeatable; new exec mode only)
  --image <file>                 Attach image file (repeatable; exec & resume modes)
  --json                         Stream JSONL events to stdout
  --skip-git-repo-check          Allow running outside a Git repository
  --dry-run                      Print resolved parameters and command without running codex
  -h, --help                     Show this help message
EOF
  exit 2
}

die() {
  echo "Error: $*" >&2
  exit 1
}

require_arg() {
  if [[ $# -lt 2 || -z "${2:-}" ]]; then
    die "Missing value for option $1"
  fi
}

normalize_input_path() {
  local raw="$1"
  case "$raw" in
    /*) printf '%s\n' "$raw" ;;
    *)  printf './%s\n' "$raw" ;;
  esac
}

resolve_abs_dir() {
  local target
  target="$(normalize_input_path "$1")"
  [[ -d "$target" ]] || die "Directory not found: $1"
  (CDPATH='' cd -- "$target" >/dev/null && pwd -P) || die "Failed to resolve directory: $1"
}

resolve_abs_existing_file() {
  local target dir_part base_part abs_dir
  target="$(normalize_input_path "$1")"
  [[ -f "$target" ]] || die "File not found: $1"
  dir_part="$(dirname -- "$target")"
  base_part="$(basename -- "$target")"
  abs_dir="$(CDPATH='' cd -- "$dir_part" >/dev/null && pwd -P)" || die "Failed to resolve parent directory for: $1"
  printf '%s/%s\n' "$abs_dir" "$base_part"
}

resolve_abs_path_maybe_new() {
  local raw="$1"
  case "$raw" in
    /*) printf '%s\n' "$raw" ;;
    *)  printf '%s/%s\n' "$(pwd -P)" "$raw" ;;
  esac
}

ROLE=""
WORK_DIR=""
PROMPT_FILE=""
RESUME=""
REVIEW=0
UNCOMMITTED=0
BASE=""
COMMIT=""
TITLE=""
OUTPUT_FILE=""
OUTPUT_SCHEMA=""
MODEL=""
REASONING=""
SANDBOX=""
PROFILE=""
WORKTREE=0
JSON_OUT=0
SKIP_GIT_REPO_CHECK=0
DRY_RUN=0
ADD_DIRS=()
IMAGES=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --role) require_arg "$@"; ROLE="$2"; shift 2 ;;
    --workdir) require_arg "$@"; WORK_DIR="$2"; shift 2 ;;
    --prompt) require_arg "$@"; PROMPT_FILE="$2"; shift 2 ;;
    --resume) require_arg "$@"; RESUME="$2"; shift 2 ;;
    --review) REVIEW=1; shift ;;
    --uncommitted) UNCOMMITTED=1; shift ;;
    --base) require_arg "$@"; BASE="$2"; shift 2 ;;
    --commit) require_arg "$@"; COMMIT="$2"; shift 2 ;;
    --title) require_arg "$@"; TITLE="$2"; shift 2 ;;
    --output) require_arg "$@"; OUTPUT_FILE="$2"; shift 2 ;;
    --output-schema) require_arg "$@"; OUTPUT_SCHEMA="$2"; shift 2 ;;
    --model) require_arg "$@"; MODEL="$2"; shift 2 ;;
    --reasoning) require_arg "$@"; REASONING="$2"; shift 2 ;;
    --sandbox) require_arg "$@"; SANDBOX="$2"; shift 2 ;;
    --profile) require_arg "$@"; PROFILE="$2"; shift 2 ;;
    --worktree) WORKTREE=1; shift ;;
    --add-dir) require_arg "$@"; ADD_DIRS+=("$2"); shift 2 ;;
    --image) require_arg "$@"; IMAGES+=("$2"); shift 2 ;;
    --json) JSON_OUT=1; shift ;;
    --skip-git-repo-check) SKIP_GIT_REPO_CHECK=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    *) echo "Unknown argument: $1" >&2; usage ;;
  esac
done

[[ "$ROLE" == "builder" || "$ROLE" == "auditor" ]] || usage
[[ -n "$WORK_DIR" ]] || usage

if [[ -n "$RESUME" && "$REVIEW" -eq 1 ]]; then
  die "Cannot combine --resume and --review in the same invocation."
fi

if [[ -n "$RESUME" && "$ROLE" != "builder" ]]; then
  die "--resume is restricted to --role builder because codex exec resume inherits the original session permissions and cannot enforce read-only."
fi

if [[ "$REVIEW" -eq 1 && "$ROLE" != "auditor" ]]; then
  die "--review is strictly read-only and requires --role auditor."
fi

REVIEW_SELECTORS=0
[[ "$UNCOMMITTED" -eq 1 ]] && REVIEW_SELECTORS=$((REVIEW_SELECTORS + 1))
[[ -n "$BASE" ]] && REVIEW_SELECTORS=$((REVIEW_SELECTORS + 1))
[[ -n "$COMMIT" ]] && REVIEW_SELECTORS=$((REVIEW_SELECTORS + 1))

if [[ "$REVIEW" -eq 0 && ( "$REVIEW_SELECTORS" -gt 0 || -n "$TITLE" ) ]]; then
  die "--uncommitted, --base, --commit, and --title are only valid with --review."
fi

if [[ "$REVIEW" -eq 1 ]]; then
  REVIEW_INPUTS="$REVIEW_SELECTORS"
  [[ -n "$PROMPT_FILE" ]] && REVIEW_INPUTS=$((REVIEW_INPUTS + 1))
  if [[ "$REVIEW_INPUTS" -ne 1 ]]; then
    die "--review requires exactly one of --uncommitted, --base, --commit, or --prompt."
  fi
  if [[ -n "$TITLE" && -z "$COMMIT" ]]; then
    die "--title is only valid together with --commit in --review mode."
  fi
  if [[ -n "$OUTPUT_SCHEMA" ]]; then
    die "--output-schema is only supported for new exec and --resume runs (not --review)."
  fi
elif [[ -z "$PROMPT_FILE" ]]; then
  die "--prompt is required unless --review is specified."
fi

if [[ "$ROLE" == "auditor" && -n "$SANDBOX" && "$SANDBOX" != "read-only" ]]; then
  die "Role auditor is strictly read-only; --sandbox cannot be set to a writable mode."
fi

if [[ -n "$RESUME" && ( -n "$PROFILE" || "${#ADD_DIRS[@]}" -gt 0 ) ]]; then
  die "--profile and --add-dir are only supported for new exec runs (not --resume)."
fi

if [[ "$REVIEW" -eq 1 && ( -n "$PROFILE" || "${#ADD_DIRS[@]}" -gt 0 || "${#IMAGES[@]}" -gt 0 ) ]]; then
  die "--profile, --add-dir, and --image are not supported with --review."
fi

MODE="exec"
if [[ -n "$RESUME" ]]; then
  MODE="resume"
elif [[ "$REVIEW" -eq 1 ]]; then
  MODE="review"
fi

if [[ "$WORKTREE" -eq 1 && ( "$MODE" != "exec" || "$ROLE" != "builder" ) ]]; then
  die "--worktree is only supported for new --role builder runs."
fi

RESOLVED_WORKDIR="$(resolve_abs_dir "$WORK_DIR")"

RESOLVED_PROMPT=""
if [[ -n "$PROMPT_FILE" ]]; then
  RESOLVED_PROMPT="$(resolve_abs_existing_file "$PROMPT_FILE")"
fi

RESOLVED_OUTPUT=""
if [[ -n "$OUTPUT_FILE" ]]; then
  RESOLVED_OUTPUT="$(resolve_abs_path_maybe_new "$OUTPUT_FILE")"
fi

RESOLVED_SCHEMA=""
if [[ -n "$OUTPUT_SCHEMA" ]]; then
  RESOLVED_SCHEMA="$(resolve_abs_existing_file "$OUTPUT_SCHEMA")"
fi

RESOLVED_ADD_DIRS=()
if [[ "${#ADD_DIRS[@]}" -gt 0 ]]; then
  for dir_item in "${ADD_DIRS[@]}"; do
    RESOLVED_ADD_DIRS+=("$(resolve_abs_dir "$dir_item")")
  done
fi

RESOLVED_IMAGES=()
if [[ "${#IMAGES[@]}" -gt 0 ]]; then
  for img_item in "${IMAGES[@]}"; do
    RESOLVED_IMAGES+=("$(resolve_abs_existing_file "$img_item")")
  done
fi

# Resolve model:
# - In resume mode: omit -m by default so codex exec resume inherits the original session's model
#   and preserves prompt cache affinity; only forward -m when --model is explicitly specified.
# - In exec/review modes: explicit flag -> role env -> global env -> built-in pool (builder=gpt-6.3-astra, auditor=gpt-6.3-astra; gpt-6.2-sol / gpt-6.2-astra via explicit override)
#   Pass 'default' explicitly to omit -m and use ~/.codex/config.toml.
INHERIT_MODEL=0
if [[ "$MODE" == "resume" && -z "$MODEL" ]]; then
  INHERIT_MODEL=1
  MODEL="inherit"
elif [[ -z "$MODEL" ]]; then
  if [[ "$ROLE" == "auditor" && -n "${AGY_CODEX_AUDITOR_MODEL:-}" ]]; then
    MODEL="$AGY_CODEX_AUDITOR_MODEL"
  elif [[ "$ROLE" == "builder" && -n "${AGY_CODEX_BUILDER_MODEL:-}" ]]; then
    MODEL="$AGY_CODEX_BUILDER_MODEL"
  elif [[ -n "${AGY_CODEX_MODEL:-}" ]]; then
    MODEL="$AGY_CODEX_MODEL"
  elif [[ "$ROLE" == "auditor" ]]; then
    MODEL="gpt-6.3-astra"
  else
    MODEL="gpt-6.3-astra"
  fi
fi

# Resolve and validate reasoning effort strictly (case-sensitive floor=medium, ceiling=max)
# In resume mode, omit -c model_reasoning_effort=... by default to inherit the session's baseline
# and prevent unnecessary prompt cache invalidation unless --reasoning is explicitly passed.
INHERIT_REASONING=0
if [[ "$MODE" == "resume" && -z "$REASONING" ]]; then
  INHERIT_REASONING=1
  REASONING="inherit"
else
  if [[ -z "$REASONING" ]]; then
    if [[ -n "${AGY_CODEX_REASONING:-}" ]]; then
      REASONING="$AGY_CODEX_REASONING"
    elif [[ "$ROLE" == "builder" ]]; then
      REASONING="medium"
    else
      REASONING="high"
    fi
  fi
  case "$REASONING" in
    medium|high|xhigh|max) ;;
    *) die "Invalid reasoning effort: '$REASONING' (expected one of: medium, high, xhigh, max)." ;;
  esac
fi

# Resolve sandbox for new exec runs
RESOLVED_SANDBOX=""
if [[ "$MODE" == "exec" ]]; then
  if [[ "$ROLE" == "auditor" ]]; then
    RESOLVED_SANDBOX="read-only"
  elif [[ -n "$SANDBOX" ]]; then
    RESOLVED_SANDBOX="$SANDBOX"
  elif [[ -n "${AGY_CODEX_BUILDER_SANDBOX:-}" ]]; then
    RESOLVED_SANDBOX="$AGY_CODEX_BUILDER_SANDBOX"
  else
    RESOLVED_SANDBOX="workspace-write"
  fi

  case "$RESOLVED_SANDBOX" in
    read-only|workspace-write|danger-full-access) ;;
    *) die "Invalid sandbox mode: '$RESOLVED_SANDBOX' (expected read-only|workspace-write|danger-full-access)" ;;
  esac
fi

# Resolve path-valued AGY_CODEX_BIN before changing into RESOLVED_WORKDIR
CODEX_BIN="${AGY_CODEX_BIN:-codex}"
case "$CODEX_BIN" in
  */*)
    if [[ "$DRY_RUN" -eq 0 ]]; then
      CODEX_BIN="$(resolve_abs_existing_file "$CODEX_BIN")"
    else
      CODEX_BIN="$(resolve_abs_path_maybe_new "$CODEX_BIN")"
    fi
    ;;
esac

if [[ "$DRY_RUN" -eq 0 ]]; then
  command -v "$CODEX_BIN" >/dev/null 2>&1 || die "Codex CLI binary not found: $CODEX_BIN"
fi

ARGS=(exec)
if [[ "$MODE" == "resume" ]]; then
  ARGS+=(resume)
elif [[ "$MODE" == "review" ]]; then
  ARGS+=(review)
fi

if [[ "$INHERIT_MODEL" -eq 0 && -n "$MODEL" && "$MODEL" != "default" ]]; then
  ARGS+=(-m "$MODEL")
fi

if [[ "$INHERIT_REASONING" -eq 0 && -n "$REASONING" ]]; then
  ARGS+=(-c "model_reasoning_effort=$REASONING")
fi

if [[ "$MODE" == "exec" ]]; then
  ARGS+=(-s "$RESOLVED_SANDBOX")
  if [[ -n "$PROFILE" ]]; then
    ARGS+=(-p "$PROFILE")
  fi
  if [[ "${#RESOLVED_ADD_DIRS[@]}" -gt 0 ]]; then
    for dir_path in "${RESOLVED_ADD_DIRS[@]}"; do
      ARGS+=(--add-dir "$dir_path")
    done
  fi
fi

if [[ "$MODE" == "review" ]]; then
  if [[ "$UNCOMMITTED" -eq 1 ]]; then
    ARGS+=(--uncommitted)
  elif [[ -n "$BASE" ]]; then
    ARGS+=(--base "$BASE")
  elif [[ -n "$COMMIT" ]]; then
    ARGS+=(--commit "$COMMIT")
  fi
  if [[ -n "$TITLE" ]]; then
    ARGS+=(--title "$TITLE")
  fi
fi

if [[ "${#RESOLVED_IMAGES[@]}" -gt 0 ]]; then
  for img_path in "${RESOLVED_IMAGES[@]}"; do
    ARGS+=(--image "$img_path")
  done
fi

if [[ "$WORKTREE" -eq 1 ]]; then
  ARGS+=(--worktree)
fi

if [[ "$SKIP_GIT_REPO_CHECK" -eq 1 ]]; then
  ARGS+=(--skip-git-repo-check)
fi

if [[ "$JSON_OUT" -eq 1 ]]; then
  ARGS+=(--json)
fi

if [[ -n "$RESOLVED_SCHEMA" ]]; then
  ARGS+=(--output-schema "$RESOLVED_SCHEMA")
fi

if [[ -n "$RESOLVED_OUTPUT" ]]; then
  if [[ "$DRY_RUN" -eq 0 ]]; then
    mkdir -p "$(dirname -- "$RESOLVED_OUTPUT")"
  fi
  ARGS+=(-o "$RESOLVED_OUTPUT")
fi

if [[ "$MODE" == "resume" ]]; then
  RESUME_LOWER="$(printf '%s' "$RESUME" | tr '[:upper:]' '[:lower:]')"
  if [[ "$RESUME_LOWER" == "last" ]]; then
    ARGS+=(--last)
  else
    ARGS+=("$RESUME")
  fi
fi

if [[ -n "$RESOLVED_PROMPT" ]]; then
  ARGS+=(-)
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "DRY_RUN=true"
  echo "MODE=$MODE"
  echo "ROLE=$ROLE"
  echo "MODEL=$MODEL"
  echo "REASONING=$REASONING"
  echo "WORKDIR=$RESOLVED_WORKDIR"
  echo "PROMPT_FILE=$RESOLVED_PROMPT"
  echo "OUTPUT_FILE=$RESOLVED_OUTPUT"
  printf 'COMMAND=%q' "$CODEX_BIN"
  for arg in "${ARGS[@]}"; do
    printf ' %q' "$arg"
  done
  printf '\n'
  exit 0
fi

CDPATH='' cd -- "$RESOLVED_WORKDIR" >/dev/null
if [[ -n "$RESOLVED_PROMPT" ]]; then
  exec "$CODEX_BIN" "${ARGS[@]}" < "$RESOLVED_PROMPT"
else
  exec "$CODEX_BIN" "${ARGS[@]}"
fi
