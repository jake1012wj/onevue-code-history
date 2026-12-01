#!/usr/bin/env bash
set -euo pipefail
repo="${1:?repo}"; title="${2:?title}"
day="$(date +%F)"; month="$(date +%Y-%m)"
mkdir -p "history/$month"
file="history/$month/$day.md"
[ -f "$file" ] || printf '# %s code changes\n\n' "$day" > "$file"
printf '## %s — %s\n\n' "$repo" "$title" >> "$file"
printf -- '- 记录时间：%s\n- 详细记录：待补充\n\n' "$(date -Iseconds)" >> "$file"
echo "$file"
