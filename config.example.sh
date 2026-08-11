#!/usr/bin/env bash
# Example machine-specific config for reflect-loop-capture.
#
# Copy to ~/.config/reflect-loop/config.sh and edit, or just run ./setup.sh which
# generates it for you. Lives OUTSIDE the plugin so `claude plugin update` never
# overwrites it. Only VAULT_ROOT is required.

# REQUIRED: absolute path to your Obsidian vault (or any folder to store notes in).
VAULT_ROOT="$HOME/Documents/MyVault"

# Folder name/label for WORK sessions. Personal sessions go under "Personal".
WORK_LABEL="Work"

# OPTIONAL: sessions whose working directory is under one of these roots are
# auto-classified as "work" (no content read needed). Leave empty to always
# classify from conversation content.
WORK_REPO_ROOTS=(
  "$HOME/work"
  # "$HOME/code/my-employer"
)

# OPTIONAL: spend the strongest model on your biggest sessions.
# MODEL_LARGE="claude-opus-4-8"

# OPTIONAL: repo doc dirs whose new/changed markdown is copied in as attachments.
# DOC_DIRS=( "docs/plans" "docs/specs" "docs/design" "docs/adr" )
