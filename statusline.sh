#!/bin/bash
# Claude Code status line script.
# Combines the 5h API bar and 7d burn-rate bar into a single line.
#
# Reads the Claude Code status line JSON from STDIN.
# Output:  🧠 Sonnet 4.6 │ 📁 my_project │ 5h ▓░░░░ 🟢 4h32m │ 7d ▓▓░░░ 🟢
#
# Installation:
#   chmod +x ~/.claude/statusline.sh
#   Add to ~/.claude/settings.json:
#     { "statusLine": { "type": "command", "command": "~/.claude/statusline.sh" } }

set -euo pipefail

# --- Configuration ---
# Weekend days for burn-rate calculation. 1=Mon … 7=Sun.
# "5,6" = Fri+Sat (Israel), "6,7" = Sat+Sun (most countries), "" = none.
WEEKEND_DAYS="5,6"

input=$(cat)

# --- Model name and project folder ---
MODEL=$(echo "$input" | jq -r '.model.display_name // "?"')
RAW_DIR=$(echo "$input" | jq -r '.workspace.project_dir // ""')
if [ -n "$RAW_DIR" ]; then
  DIR=$(basename "$RAW_DIR")
else
  DIR="?"
fi

# --- 5h API bar ---
bar_5h=$(echo "$input" | claude-usage-5h.sh 2>/dev/null || echo "5h ????? ⚪ ?")

# --- 7d burn-rate bar ---
bar_7d=$(claude-usage-7d.sh -b -w "$WEEKEND_DAYS" 2>/dev/null || echo "7d ????? ⚪")

printf "🧠 %s │ 📁 %s │ %s │ %s\n" "$MODEL" "$DIR" "$bar_5h" "$bar_7d"
