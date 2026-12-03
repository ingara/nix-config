#!/usr/bin/env bash
# Usage: bash claude-statusline-test.sh <renderer command...>
set -euo pipefail

repo=example-statusline-workspace
model='Opus 5.5 · high'
pr='#123 ●'
changes='+128 −34'
payload='{
  "workspace": {"repo": {"name": "example-statusline-workspace"}, "current_dir": "/dev/null"},
  "model": {"display_name": "Opus 5.5"}, "effort": {"level": "high"},
  "pr": {"number": 123, "review_state": "pending"},
  "cost": {"total_lines_added": 128, "total_lines_removed": 34}
}'

check() {
  local width=$1 duration=$2 facts=$3 input=$payload line expected=$repo
  if [ "$duration" != absent ]; then
    input=$(jq --argjson ms "$duration" '.cost.total_api_duration_ms = $ms' <<<"$input")
  fi
  line=$(env -u NO_COLOR -u CLAUDE_STATUSLINE_DEBUG COLUMNS="$width" XDG_CONFIG_HOME=/dev/null \
    "${renderer[@]}" <<<"$input" | sed -E $'s/\033\\[[0-9;]*m//g')
  if [ -n "$facts" ]; then
    printf -v expected '%s%*s%s' "$repo" \
      "$((width - 4 - $(jq -Rn --arg text "$repo$facts" '$text | length')))" '' "$facts"
  fi
  if [ "$line" != "$expected" ]; then
    printf 'width=%s, duration=%s\nexpected: %s\nactual:   %s\n' "$width" "$duration" "$expected" "$line" >&2
    return 1
  fi
}

renderer=("$@")
for duration in absent 0 '"invalid"' -1000; do
  check 120 "$duration" "$model   $pr   $changes"
done
check 120 500 "$model   ⧖ <1s   $pr   $changes"
check 120 45999 "$model   ⧖ 45s   $pr   $changes"
check 120 2099999 "$model   ⧖ 34m   $pr   $changes"
check 120 3600000 "$model   ⧖ 1h   $pr   $changes"
check 80 4379999 "$model   ⧖ 1h12m   $pr   $changes"
check 78 4379999 "$model   ⧖ 1h12m   $pr"
check 67 4379999 "$model   ⧖ 1h12m"
check 58 4379999 "$model"
check 48 4379999 ''
printf 'Model-time renderer fixtures passed.\n'
