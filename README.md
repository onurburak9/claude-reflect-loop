# reflect-loop-capture

A Claude Code plugin that **automatically captures every session into an Obsidian vault** —
a high-signal, summary-only note per session, filed under **Work** or **Personal**, with an
append-only per-folder index. It's a personal-growth / interview-prep archive that fills
itself while you work.

## What it does

When a Claude Code session ends, a `SessionEnd` hook fires a **detached, headless `claude`
worker** that:
1. Reads the session transcript (never blocks your terminal; runs in the background).
2. Classifies the session **work vs personal** (by working directory, then by content).
3. Always appends a one-line breadcrumb to that folder's `_index.md` (append-only — never
   rewritten).
4. Writes a full note **only when the session has transferable value** — a concept learned,
   a root cause, a design decision + rationale, a tradeoff/conflict, or substantive shipped
   work. Routine "is it done / safe to merge" sessions stay ledger-only.
5. Copies any design docs (`docs/plans`, `docs/specs`, …) created that session as attachments.

Notes capture a **Technical Q&A & knowledge gaps** section (what you asked, what you learned,
what to study) — the interview-prep payoff. Raw transcripts are never stored.

Model cost is controlled by **size-based routing**: short sessions use a cheap model, large
decision-rich ones use a stronger model (configurable).

## Prerequisites

- Claude Code CLI (`claude`)
- `jq` (`brew install jq` on macOS)
- An Obsidian vault — or any folder — to store notes in

## Install

```bash
# 1. Add this repo as a plugin marketplace
claude plugin marketplace add onurburak9/claude-reflect-loop

# 2. Install the plugin
claude plugin install reflect-loop-capture@reflect-loop

# 3. Configure your vault (interactive) — run from a clone of this repo
git clone https://github.com/onurburak9/claude-reflect-loop
cd claude-reflect-loop && ./setup.sh
```

> Using your own fork instead? Swap `onurburak9` for your GitHub username in the
> `marketplace add` and `git clone` commands above.

`setup.sh` writes your machine-specific config to `~/.config/reflect-loop/config.sh`
(outside the plugin, so `claude plugin update` never overwrites it). Only your **vault path**
is required. See `config.example.sh` for all options.

Then start a **new** session — the plugin auto-loads and capture begins.

## Configure

Everything is in `~/.config/reflect-loop/config.sh` (or set `REFLECT_CONFIG` to point
elsewhere). Common knobs:

- `VAULT_ROOT` — where notes go **(required)**
- `WORK_LABEL` — folder name for work sessions (default `Work`)
- `WORK_REPO_ROOTS=( … )` — paths that auto-classify as work
- `MODEL_SMALL` / `MODEL_MEDIUM` / `MODEL_LARGE`, `SMALL_MAX_EVENTS`, `LARGE_MIN_EVENTS` — model routing
- `MIN_TRANSCRIPT_EVENTS` — Layer-0 filter (raise to capture fewer short sessions)
- `DOC_DIRS=( … )` — which repo doc dirs to copy as attachments

## Verify / troubleshoot

```bash
claude plugin details reflect-loop-capture          # should list 1 SessionEnd hook
tail ~/.claude/reflect-loop/logs/$(date +%F).log     # [spawn]/[skip] lines per session
```
If a session wasn't captured, the log says why (trivial, vault missing, jq missing, …).

## Why a plugin (durability)

The hook is provided by this **plugin**, not `~/.claude/settings.json`. Claude Code's
partial settings rewrites can silently strip `hooks` from `settings.json`
([#62486](https://github.com/anthropics/claude-code/issues/62486)); a plugin's own
`hooks/hooks.json` is immune to that. Everything runs via `${CLAUDE_PLUGIN_ROOT}`, so the
plugin is self-contained and portable.

## Disable

```bash
claude plugin disable reflect-loop-capture@reflect-loop
```

## Develop / test

```bash
for t in tests/test-*.sh; do bash "$t"; done   # unit tests (no LLM calls)
```

## Layout

```
.claude-plugin/plugin.json        plugin manifest
.claude-plugin/marketplace.json   marketplace manifest (so it's installable)
hooks/hooks.json                  SessionEnd -> scripts/on-session-end.sh
scripts/on-session-end.sh         hook: guard, Layer-0 filter, classify, size-route, spawn
scripts/run-worker.sh             builds + runs the detached headless summarizer
scripts/prompt.md                 the summarizer prompt (edit to tune the capture bar)
scripts/config.sh                 defaults + loads your user config
config.example.sh / setup.sh      machine config template + interactive setup
tests/                            bash unit tests
```
