#!/usr/bin/env bash
# reflect-loop-capture configuration. Sourced by the hook and worker.
#
# Precedence (highest first):
#   1. REFLECT_* environment variables (used by tests / one-off overrides)
#   2. Your user config file (machine-specific; created by setup.sh)
#   3. Built-in defaults below
#
# Your user config lives OUTSIDE this plugin so `claude plugin update` never
# overwrites it. Default location: ~/.config/reflect-loop/config.sh
# (override the location with REFLECT_CONFIG). Run ./setup.sh to create it.

# --- 1. Load machine-specific user config, if present -----------------------
USER_CONFIG="${REFLECT_CONFIG:-$HOME/.config/reflect-loop/config.sh}"
if [ -f "$USER_CONFIG" ]; then
  # shellcheck source=/dev/null
  source "$USER_CONFIG"
fi

# --- 2. Vault (REQUIRED) -----------------------------------------------------
# Path to your Obsidian vault (or any folder). No default: if unset, the hook
# logs an error and exits without doing anything. Set it via setup.sh.
VAULT_ROOT="${REFLECT_VAULT_ROOT:-${VAULT_ROOT:-}}"
SESSIONS_DIR="$VAULT_ROOT/Sessions"

# --- 3. Domains: Work vs Personal -------------------------------------------
# WORK_LABEL is the folder name (and label) for work sessions. Personal sessions
# always go under "Personal". Each folder keeps its own append-only _index.md.
WORK_LABEL="${REFLECT_WORK_LABEL:-${WORK_LABEL:-Work}}"
WORK_DIR="$SESSIONS_DIR/$WORK_LABEL"
PERSONAL_DIR="$SESSIONS_DIR/Personal"
LEDGER_NAME="${REFLECT_LEDGER_NAME:-_index.md}"
WORK_LEDGER="$WORK_DIR/$LEDGER_NAME"
PERSONAL_LEDGER="$PERSONAL_DIR/$LEDGER_NAME"

# --- 4. Logs -----------------------------------------------------------------
LOG_DIR="${REFLECT_LOG_DIR:-$HOME/.claude/reflect-loop/logs}"

# --- 5. Summarizer model (size-based routing) --------------------------------
# The hook picks a model by transcript event count and passes it to the worker:
#   small  (<= SMALL_MAX_EVENTS)  -> MODEL_SMALL
#   large  (>= LARGE_MIN_EVENTS)  -> MODEL_LARGE
#   medium (between the two)      -> MODEL_MEDIUM
# Rationale (A/B tested): a cheap model matches a strong one on short Q&A, but
# loses fidelity on large, decision-rich sessions — so spend the strong model
# only on the substantive ones. Bump MODEL_LARGE to claude-opus-4-8 for max
# fidelity on the biggest sessions.
MODEL="${REFLECT_MODEL:-claude-sonnet-5}"          # fallback for direct worker calls
MODEL_SMALL="${REFLECT_MODEL_SMALL:-claude-haiku-4-5}"
MODEL_MEDIUM="${REFLECT_MODEL_MEDIUM:-claude-sonnet-5}"
MODEL_LARGE="${REFLECT_MODEL_LARGE:-claude-sonnet-5}"
SMALL_MAX_EVENTS="${REFLECT_SMALL_MAX:-40}"
LARGE_MIN_EVENTS="${REFLECT_LARGE_MIN:-150}"

# --- 6. Layer-0 free filter --------------------------------------------------
# Skip sessions whose transcript has fewer than this many JSONL events, before
# any (paid) model call. Kept low so short-but-crucial Q&A still reaches the
# model gate; the prompt's "worth documenting" bar is the real arbiter.
MIN_TRANSCRIPT_EVENTS="${REFLECT_MIN_EVENTS:-4}"

# --- 7. Path-first classification --------------------------------------------
# A session whose cwd is under any of these roots is classified "work" without
# needing to read content. Set WORK_REPO_ROOTS in your user config (a bash
# array). If empty, the worker classifies work-vs-personal from content instead.
if ! declare -p WORK_REPO_ROOTS >/dev/null 2>&1; then
  WORK_REPO_ROOTS=()
fi

# --- 8. Attachment source dirs -----------------------------------------------
# Markdown created/modified under these dirs (relative to cwd) is copied into
# the vault alongside the note. Override DOC_DIRS in your user config.
if ! declare -p DOC_DIRS >/dev/null 2>&1; then
  DOC_DIRS=( "docs/plans" "docs/specs" "docs/design" "docs/adr" )
fi
