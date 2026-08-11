#!/usr/bin/env bash
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="$DIR/scripts/config.sh"
fail() { echo "FAIL: $1"; exit 1; }

# helper: source config with a given env, print an expression
se() { REFLECT_CONFIG=/nonexistent REFLECT_VAULT_ROOT=/tmp/rv bash -c "source '$CFG'; $1"; }

# derived paths hang off VAULT_ROOT
out="$(se 'printf "%s|%s|%s|%s" "$SESSIONS_DIR" "$WORK_DIR" "$PERSONAL_DIR" "$WORK_LEDGER"')"
[ "$out" = "/tmp/rv/Sessions|/tmp/rv/Sessions/Work|/tmp/rv/Sessions/Personal|/tmp/rv/Sessions/Work/_index.md" ] \
  || fail "derived paths wrong: $out"

# core scalar defaults
[ "$(se 'echo $MIN_TRANSCRIPT_EVENTS')" -ge 1 ]        || fail "MIN not positive"
[ "$(se 'echo $MODEL_SMALL')"  = "claude-haiku-4-5" ]  || fail "MODEL_SMALL default"
[ "$(se 'echo $MODEL_MEDIUM')" = "claude-sonnet-5" ]   || fail "MODEL_MEDIUM default"
[ "$(se 'echo $WORK_LABEL')"   = "Work" ]              || fail "WORK_LABEL default"
[ "$(se 'echo ${#DOC_DIRS[@]}')" -ge 1 ]               || fail "DOC_DIRS empty"
se 'declare -p WORK_REPO_ROOTS >/dev/null'             || fail "WORK_REPO_ROOTS not declared"

# WORK_LABEL override reshapes the work folder
out="$(REFLECT_CONFIG=/nonexistent REFLECT_VAULT_ROOT=/tmp/rv REFLECT_WORK_LABEL=Acme bash -c "source '$CFG'; echo \$WORK_DIR")"
[ "$out" = "/tmp/rv/Sessions/Acme" ] || fail "WORK_LABEL override: $out"

# user config file supplies VAULT_ROOT + a WORK_REPO_ROOTS array
UC="$(mktemp)"; printf 'VAULT_ROOT=/tmp/fromcfg\nWORK_REPO_ROOTS=( /tmp/workroot )\n' > "$UC"
out="$(REFLECT_CONFIG="$UC" bash -c "source '$CFG'; printf '%s|%s' \"\$VAULT_ROOT\" \"\${WORK_REPO_ROOTS[0]}\"")"
[ "$out" = "/tmp/fromcfg|/tmp/workroot" ] || fail "user config not applied: $out"
rm -f "$UC"

# env beats user config
out="$(REFLECT_CONFIG="/dev/stdin" REFLECT_VAULT_ROOT=/tmp/envwins bash -c "source '$CFG'; echo \$VAULT_ROOT" <<<'VAULT_ROOT=/tmp/fromcfg')"
[ "$out" = "/tmp/envwins" ] || fail "env should beat user config: $out"

echo "PASS test-config"
