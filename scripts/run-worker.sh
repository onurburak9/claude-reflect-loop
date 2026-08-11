#!/usr/bin/env bash
# Builds and runs the headless reflect worker. Runs detached from the hook.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/config.sh"

transcript_path="${1:-}"
cwd="${2:-}"
domain_hint="${3:-unknown}"
# 4th arg = size-tier model chosen by the hook; falls back to config default.
model="${4:-$MODEL}"

PROMPT_FILE="${REFLECT_PROMPT_FILE:-$SCRIPT_DIR/prompt.md}"
prompt_body="$(cat "$PROMPT_FILE" 2>/dev/null)"

context="

---
## Session context (injected)
- transcript_path: $transcript_path
- cwd: $cwd
- domain_hint: $domain_hint
- work_label: $WORK_LABEL
- sessions_dir: $SESSIONS_DIR
- work_dir: $WORK_DIR
- personal_dir: $PERSONAL_DIR
- work_ledger: $WORK_LEDGER
- personal_ledger: $PERSONAL_LEDGER
- doc_dirs (relative to cwd): ${DOC_DIRS[*]}
"

full_prompt="$prompt_body$context"

# Assemble argv so it is testable as a unit.
argv=(
  claude
  -p "$full_prompt"
  --model "$model"
  --permission-mode bypassPermissions
  --strict-mcp-config
  --add-dir "$VAULT_ROOT"
)

if [ -n "${REFLECT_DRY_RUN:-}" ]; then
  for a in "${argv[@]}"; do printf 'ARG:%s\n' "$a"; done
  exit 0
fi

# Run in the project dir so git/file lookups resolve; guard against re-trigger.
cd "$cwd" 2>/dev/null || true
REFLECT_LOOP=1 "${argv[@]}"
