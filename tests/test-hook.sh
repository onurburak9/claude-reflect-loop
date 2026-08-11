#!/usr/bin/env bash
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$DIR/scripts/on-session-end.sh"
FIX="$DIR/tests/fixtures"
fail() { echo "FAIL: $1"; exit 1; }

TMP="$(mktemp -d)"
VAULT="$TMP/vault"; mkdir -p "$VAULT/Sessions"
LOGD="$TMP/logs"
WORKROOT="$TMP/work"; mkdir -p "$WORKROOT/proj"

# machine config: vault + one work root
UC="$TMP/uconfig.sh"
printf 'VAULT_ROOT="%s"\nWORK_REPO_ROOTS=( "%s" )\n' "$VAULT" "$WORKROOT" > "$UC"

# transcripts of different sizes: small(<=40) / medium / large(>=150)
BIG="$TMP/big.jsonl";     : > "$BIG";   for i in $(seq 1 30);  do echo '{"type":"user"}' >> "$BIG";   done
MED="$TMP/med.jsonl";     : > "$MED";   for i in $(seq 1 100); do echo '{"type":"user"}' >> "$MED";   done
LARGE="$TMP/large.jsonl"; : > "$LARGE"; for i in $(seq 1 200); do echo '{"type":"user"}' >> "$LARGE"; done

run() { REFLECT_DRY_RUN=1 REFLECT_CONFIG="$UC" REFLECT_LOG_DIR="$LOGD" bash "$HOOK"; }

# 1. recursion guard: REFLECT_LOOP set => no output
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$BIG" "$WORKROOT/proj" \
  | REFLECT_LOOP=1 REFLECT_DRY_RUN=1 REFLECT_CONFIG="$UC" REFLECT_LOG_DIR="$LOGD" bash "$HOOK")"
[ -z "$out" ] || fail "guard should suppress, got: $out"

# 2. trivial transcript => skip
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$FIX/trivial.jsonl" "$WORKROOT/proj" | run)"
[[ "$out" != *WOULD_SPAWN* ]] || fail "trivial should skip: $out"

# 3. missing transcript => skip
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "/no/such.jsonl" "$WORKROOT/proj" | run)"
[[ "$out" != *WOULD_SPAWN* ]] || fail "missing transcript should skip: $out"

# 4. work cwd, small => domain=work, model=haiku
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$BIG" "$WORKROOT/proj" | run)"
[[ "$out" == "WOULD_SPAWN|$BIG|$WORKROOT/proj|work|claude-haiku-4-5" ]] || fail "work small: $out"

# 5. non-work cwd => domain=unknown
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$BIG" "/tmp/random" | run)"
[[ "$out" == "WOULD_SPAWN|$BIG|/tmp/random|unknown|claude-haiku-4-5" ]] || fail "unknown small: $out"

# 6. vault path missing => skip
BADUC="$TMP/bad.sh"; printf 'VAULT_ROOT="%s"\n' "$TMP/nope" > "$BADUC"
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$BIG" "/tmp/random" \
  | REFLECT_DRY_RUN=1 REFLECT_CONFIG="$BADUC" REFLECT_LOG_DIR="$LOGD" bash "$HOOK")"
[[ "$out" != *WOULD_SPAWN* ]] || fail "missing vault should skip: $out"

# 6b. VAULT_ROOT unset entirely => skip (no crash)
EMPTYUC="$TMP/empty.sh"; : > "$EMPTYUC"
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$BIG" "/tmp/random" \
  | REFLECT_DRY_RUN=1 REFLECT_CONFIG="$EMPTYUC" REFLECT_LOG_DIR="$LOGD" bash "$HOOK")"
[[ "$out" != *WOULD_SPAWN* ]] || fail "unset vault should skip: $out"

# 7. medium => sonnet
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$MED" "$WORKROOT/proj" | run)"
[[ "$out" == "WOULD_SPAWN|$MED|$WORKROOT/proj|work|claude-sonnet-5" ]] || fail "medium sonnet: $out"

# 8. large => large tier (sentinel override proves the branch + threshold)
out="$(printf '{"transcript_path":"%s","cwd":"%s"}' "$LARGE" "$WORKROOT/proj" \
  | REFLECT_DRY_RUN=1 REFLECT_CONFIG="$UC" REFLECT_LOG_DIR="$LOGD" REFLECT_MODEL_LARGE="big-sentinel" bash "$HOOK")"
[[ "$out" == "WOULD_SPAWN|$LARGE|$WORKROOT/proj|work|big-sentinel" ]] || fail "large sentinel: $out"

rm -rf "$TMP"
echo "PASS test-hook"
