#!/bin/bash
# Claude Code context-window status bar.
# Reads the Claude Code status line JSON from STDIN and renders
# a compact 5-slot bar for the context window (5h) usage,
# plus the remaining time in the 5-hour session window.

set -euo pipefail

input=$(cat)

PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)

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

# Build a 5-slot progress bar: each slot = 20%.
filled=$(( (PCT + 10) / 20 ))
[ "$filled" -gt 5 ] && filled=5
bar=""
for i in 1 2 3 4 5; do
  if [ "$i" -le "$filled" ]; then
    bar="${bar}▓"
  else
    bar="${bar}░"
  fi
done

# Icon: green <50%, yellow 50-90%, red 90%+
if [ "$PCT" -ge 90 ]; then
  icon="🔴"
elif [ "$PCT" -ge 50 ]; then
  icon="🟡"
else
  icon="🟢"
fi

printf "5h %s %s %s\n" "$bar" "$icon" "$REST"
