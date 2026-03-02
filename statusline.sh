#!/bin/bash
# Example Claude Code status line script.
# Combines the 5h context bar and 7d burn-rate bar into a single line.
#
# Reads the Claude Code status line JSON from STDIN and calls
# claude-usage-7d.sh for the 7-day burn rate (cached by default).
#
# Output:  🧠 Opus │ 📁 my_project │ 5h ▓░░░░ 🟢 2h05m30s │ 3/7d ▓▓░░░░░ 🟢
#
# Installation:
#   1. Copy to ~/.claude/statusline.sh (or anywhere you like)
#   2. chmod +x ~/.claude/statusline.sh
#   3. Edit the WEEKEND_DAYS variable below to match your locale
#   4. Add to ~/.claude/settings.json:
#      { "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" } }

set -euo pipefail

# --- Configuration ---
# Set weekend days for the 7d burn-rate calculation.
# 1=Mon … 7=Sun.  Examples: "5,6" (Israel), "6,7" (most countries), "" (none).
WEEKEND_DAYS="5,6"

input=$(cat)

# --- Model name and project folder ---
MODEL=$(echo "$input" | jq -r '.model.display_name')
PROJ_DIR=$(echo "$input" | jq -r '.workspace.project_dir')
DIR=$(basename "$PROJ_DIR")
BRANCH=$(git -C "$PROJ_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
[ -n "$BRANCH" ] && DIR="${DIR}/${BRANCH}"

# --- 5h API bar (delegates to claude-usage-5h.sh) ---
bar_5h=$(echo "$input" | claude-usage-5h.sh 2>/dev/null || echo "5h ????? ⚪")

# --- 7d burn-rate bar (from cached CLI script) ---
bar_7d=$(claude-usage-7d.sh -b -w "$WEEKEND_DAYS" 2>/dev/null || echo "7d ????? ⚪")

printf "🧠 %s │ 📁 %s │ %s │ %s\n" "$MODEL" "$DIR" "$bar_5h" "$bar_7d"
