#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: dispatch-codex.sh --role <builder|auditor> --prompt <file> --workdir <dir> [--output <file>] [--model <name>] [--reasoning <low|medium|high>]
EOF
  exit 2
}

ROLE=""
PROMPT_FILE=""
WORK_DIR=""
OUTPUT_FILE=""
MODEL=""
REASONING="high"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --role) ROLE="${2:-}"; shift 2 ;;
    --prompt) PROMPT_FILE="${2:-}"; shift 2 ;;
    --workdir) WORK_DIR="${2:-}"; shift 2 ;;
    --output) OUTPUT_FILE="${2:-}"; shift 2 ;;
    --model) MODEL="${2:-}"; shift 2 ;;
    --reasoning) REASONING="${2:-}"; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown argument: $1" >&2; usage ;;
  esac
done

[[ "$ROLE" == "builder" || "$ROLE" == "auditor" ]] || usage
[[ -f "$PROMPT_FILE" ]] || { echo "Prompt file not found: $PROMPT_FILE" >&2; exit 1; }
[[ -d "$WORK_DIR" ]] || { echo "Working directory not found: $WORK_DIR" >&2; exit 1; }

if [[ -z "$MODEL" ]]; then
  if [[ "$ROLE" == "auditor" ]]; then
    MODEL="gpt-6.2-astra"
  else
    MODEL="gpt-6.2-sol"
  fi
fi

if [[ "$ROLE" == "auditor" ]]; then
  SANDBOX="read-only"
else
  SANDBOX="danger-full-access"
fi

ARGS=(exec -m "$MODEL" -c "model_reasoning_effort=\"$REASONING\"" -s "$SANDBOX")
if [[ -n "$OUTPUT_FILE" ]]; then
  mkdir -p "$(dirname "$OUTPUT_FILE")"
  ARGS+=(-o "$OUTPUT_FILE")
fi
ARGS+=(-)

cd "$WORK_DIR"
exec codex "${ARGS[@]}" < "$PROMPT_FILE"
