#!/bin/bash
# Claude Code 5-hour session status.
# Reads the Claude Code status line JSON from STDIN and renders
# the tokens consumed this session and the remaining time in the
# 5-hour session window.

set -euo pipefail

input=$(cat)

# Tokens consumed this session (input + output, cumulative).
TOKENS=$(echo "$input" | jq -r '
  ((.context_window.total_input_tokens // 0) +
   (.context_window.total_output_tokens // 0))
')
TOK_STR=$(echo "$TOKENS" | awk '{
  if ($1 >= 1000) printf "%.1fk", $1/1000
  else            printf "%d",    $1
}')

# Remaining time in the 5-hour session window.
# We track start time by session_id so the clock resets with each new session
# rather than drifting with total process uptime (total_duration_ms).
SESSION_ID=$(echo "$input" | jq -r '.session_id // ""')
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/claude-usage"
NOW=$(date +%s)

if [ -n "$SESSION_ID" ]; then
  SESSION_CACHE="$CACHE_DIR/5h-start-$SESSION_ID"
  mkdir -p "$CACHE_DIR"
  [ ! -f "$SESSION_CACHE" ] && echo "$NOW" > "$SESSION_CACHE"
  SESSION_START=$(cat "$SESSION_CACHE")
  ELAPSED_S=$(( NOW - SESSION_START ))
else
  ELAPSED_S=0
fi

REMAINING_S=$(( 5 * 3600 - ELAPSED_S ))
[ "$REMAINING_S" -lt 0 ] && REMAINING_S=0
REMAINING_H=$(( REMAINING_S / 3600 ))
REMAINING_M=$(( (REMAINING_S % 3600) / 60 ))
if [ "$REMAINING_H" -gt 0 ]; then
  REST="${REMAINING_H}h$(printf '%02d' "$REMAINING_M")m"
else
  REST="${REMAINING_M}m"
fi

printf "5h %s %s\n" "$TOK_STR" "$REST"
