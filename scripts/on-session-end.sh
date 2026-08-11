#!/usr/bin/env bash
# SessionEnd hook: decide whether to capture this session, then spawn the worker
# detached. MUST always exit 0 and never block. No `set -e`.
set -uo pipefail

# 1. Recursion guard — the worker runs with REFLECT_LOOP=1.
if [ -n "${REFLECT_LOOP:-}" ]; then
  exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/config.sh"

mkdir -p "$LOG_DIR" 2>/dev/null
LOG_FILE="$LOG_DIR/$(date +%Y-%m-%d).log"
log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG_FILE" 2>/dev/null; }

# jq is required to parse the hook payload.
if ! command -v jq >/dev/null 2>&1; then
  log "[error] jq not found; cannot parse SessionEnd payload (install jq)"
  exit 0
fi

input="$(cat)"
transcript_path="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"

# 2. Validate transcript.
if [ -z "$transcript_path" ] || [ ! -f "$transcript_path" ]; then
  log "[skip] no transcript (cwd=$cwd)"
  exit 0
fi

# 3. Layer-0 free filter: skip trivial sessions.
event_count="$(wc -l < "$transcript_path" 2>/dev/null | tr -d ' ')"
event_count="${event_count:-0}"
if [ "$event_count" -lt "$MIN_TRANSCRIPT_EVENTS" ]; then
  log "[skip] trivial ($event_count events, cwd=$cwd)"
  exit 0
fi

# 4. Vault must be configured, exist, and be writable.
if [ -z "$VAULT_ROOT" ]; then
  log "[error] VAULT_ROOT is not set — run the plugin's setup.sh to configure your vault"
  exit 0
fi
if [ ! -d "$VAULT_ROOT" ] || [ ! -w "$VAULT_ROOT" ]; then
  log "[error] vault missing/unwritable: $VAULT_ROOT"
  exit 0
fi

# 5. Path-first domain hint (work if cwd is under a configured work root).
domain_hint="unknown"
for root in "${WORK_REPO_ROOTS[@]:-}"; do
  [ -n "$root" ] || continue
  case "$cwd/" in
    "$root"/*) domain_hint="work"; break;;
  esac
done

# 6. Size-based model routing.
if   [ "$event_count" -le "$SMALL_MAX_EVENTS" ]; then chosen_model="$MODEL_SMALL"
elif [ "$event_count" -ge "$LARGE_MIN_EVENTS" ]; then chosen_model="$MODEL_LARGE"
else                                                   chosen_model="$MODEL_MEDIUM"; fi

# 7. Dry-run (tests) prints instead of spawning.
if [ -n "${REFLECT_DRY_RUN:-}" ]; then
  printf 'WOULD_SPAWN|%s|%s|%s|%s\n' "$transcript_path" "$cwd" "$domain_hint" "$chosen_model"
  exit 0
fi

# 8. Spawn the worker detached; return immediately.
log "[spawn] events=$event_count domain=$domain_hint model=$chosen_model cwd=$cwd"
REFLECT_LOOP=1 nohup "$SCRIPT_DIR/run-worker.sh" \
  "$transcript_path" "$cwd" "$domain_hint" "$chosen_model" >> "$LOG_FILE" 2>&1 &
exit 0
