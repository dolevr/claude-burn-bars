#!/bin/bash
# Claude Code 5-hour window status.
# Shows token utilization % in the current 5h window and time until reset.
# Reads Claude Code statusline JSON from STDIN (for statusline compatibility).
#
# Requires: jq, curl.
# macOS: credentials are read from the system Keychain.
# Linux: credentials are read from ~/.claude/.credentials.json.

set -euo pipefail

OS=$(uname -s)
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/claude-usage"
CACHE_FILE="$CACHE_DIR/5h-response.json"
CACHE_TTL=300  # 5 minutes

# Drain stdin (required for statusline hook compatibility).
input=$(cat)

# --- Credential helper ---

get_token() {
  if [ "$OS" = "Darwin" ]; then
    security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null \
      | jq -r '.claudeAiOauth.accessToken'
  else
    jq -r '.claudeAiOauth.accessToken' "$HOME/.claude/.credentials.json" 2>/dev/null
  fi
}

# --- Fetch API data with caching ---

cache_is_stale() {
  [ ! -f "$CACHE_FILE" ] && return 0
  local mtime
  if [ "$OS" = "Darwin" ]; then
    mtime=$(stat -f %m "$CACHE_FILE" 2>/dev/null || echo 0)
  else
    mtime=$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)
  fi
  [ $(( $(date +%s) - mtime )) -gt "$CACHE_TTL" ]
}

if cache_is_stale; then
  token=$(get_token)
  if [ -z "$token" ] || [ "$token" = "null" ]; then
    printf "5h ?\n"
    exit 0
  fi
  mkdir -p "$CACHE_DIR"
  response=$(curl -sf \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    -H "User-Agent: claude-code/2.0.32" \
    -H "Authorization: Bearer $token" \
    -H "anthropic-beta: oauth-2025-04-20" \
    "https://api.anthropic.com/api/oauth/usage" 2>/dev/null) || { printf "5h ?\n"; exit 0; }
  echo "$response" > "$CACHE_FILE"
else
  response=$(cat "$CACHE_FILE")
fi

# --- Parse five_hour data ---

utilization=$(echo "$response" | jq -r '.five_hour.utilization // empty')
resets_at=$(echo "$response"   | jq -r '.five_hour.resets_at  // empty')

if [ -z "$utilization" ]; then
  printf "5h ?\n"
  exit 0
fi

# --- Countdown to reset ---

NOW=$(date +%s)

if [ -n "$resets_at" ]; then
  if [ "$OS" = "Darwin" ]; then
    RESET_TS=$(date -j -f "%Y-%m-%dT%H:%M:%S" "${resets_at%%.*}" "+%s" 2>/dev/null || echo "$NOW")
  else
    RESET_TS=$(date -d "$resets_at" "+%s" 2>/dev/null || echo "$NOW")
  fi
  REMAINING_S=$(( RESET_TS - NOW ))
  [ "$REMAINING_S" -lt 0 ] && REMAINING_S=0
else
  REMAINING_S=0
fi

REMAINING_H=$(( REMAINING_S / 3600 ))
REMAINING_M=$(( (REMAINING_S % 3600) / 60 ))

if [ "$REMAINING_H" -gt 0 ]; then
  REST="${REMAINING_H}h$(printf '%02d' "$REMAINING_M")m"
else
  REST="${REMAINING_M}m"
fi

# --- Progress bar (5 slots, each = 20%) ---

filled=$(echo "($utilization + 10) / 20" | bc)
[ "$filled" -gt 5 ] && filled=5
bar=""
for i in 1 2 3 4 5; do
  [ "$i" -le "$filled" ] && bar="${bar}▓" || bar="${bar}░"
done

if [ "$(echo "$utilization >= 80" | bc)" -eq 1 ]; then
  icon="🔴"
else
  icon="🟢"
fi

printf "5h %s %s %s\n" "$bar" "$icon" "$REST"
