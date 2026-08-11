#!/usr/bin/env bash
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKER="$DIR/scripts/run-worker.sh"
fail() { echo "FAIL: $1"; exit 1; }

TMP="$(mktemp -d)"; VAULT="$TMP/vault"; mkdir -p "$VAULT/Sessions"
UC="$TMP/uc.sh"; printf 'VAULT_ROOT="%s"\n' "$VAULT" > "$UC"
echo "PROMPT-BODY" > "$TMP/prompt.testcopy"

out="$(REFLECT_DRY_RUN=1 REFLECT_CONFIG="$UC" REFLECT_PROMPT_FILE="$TMP/prompt.testcopy" \
  bash "$WORKER" "/tmp/t.jsonl" "/tmp/proj" "work")"

echo "$out" | grep -q "^ARG:claude$"              || fail "missing claude arg0"
echo "$out" | grep -q "^ARG:-p$"                  || fail "missing -p"
echo "$out" | grep -q "^ARG:--model$"             || fail "missing --model"
echo "$out" | grep -q "^ARG:claude-sonnet-5$"     || fail "missing default model value"
echo "$out" | grep -q "^ARG:--permission-mode$"   || fail "missing --permission-mode"
echo "$out" | grep -q "^ARG:bypassPermissions$"   || fail "missing bypassPermissions"
echo "$out" | grep -q "^ARG:--strict-mcp-config$" || fail "missing --strict-mcp-config"
echo "$out" | grep -q "^ARG:--add-dir$"           || fail "missing --add-dir"
echo "$out" | grep -q "^ARG:$VAULT$"              || fail "missing vault add-dir value"
echo "$out" | grep -q "PROMPT-BODY"               || fail "prompt body not included"
echo "$out" | grep -q "transcript_path: /tmp/t.jsonl"                 || fail "ctx transcript missing"
echo "$out" | grep -q "domain_hint: work"                            || fail "ctx domain missing"
echo "$out" | grep -q "work_ledger: .*/Sessions/Work/_index.md"      || fail "ctx work_ledger missing"
echo "$out" | grep -q "personal_ledger: .*/Sessions/Personal/_index.md" || fail "ctx personal_ledger missing"
echo "$out" | grep -q "work_label: Work"                             || fail "ctx work_label missing"

# 4th positional arg (size-tier model) overrides the default
out2="$(REFLECT_DRY_RUN=1 REFLECT_CONFIG="$UC" REFLECT_PROMPT_FILE="$TMP/prompt.testcopy" \
  bash "$WORKER" "/tmp/t.jsonl" "/tmp/proj" "work" "claude-haiku-4-5")"
echo "$out2" | grep -q "^ARG:claude-haiku-4-5$" || fail "4th-arg model not used"
if echo "$out2" | grep -q "^ARG:claude-sonnet-5$"; then fail "should not use default model when 4th arg given"; fi

rm -rf "$TMP"
echo "PASS test-worker"
