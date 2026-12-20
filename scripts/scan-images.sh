#!/usr/bin/env bash
# scan-images.sh [cwd]
# Encuentra imágenes grandes en formatos no modernos dentro de carpetas servidas estáticas.

set -uo pipefail

CWD="${1:-$(pwd)}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }

# carpetas candidatas
DIRS=(public static assets wp-content/uploads img images)
THRESHOLD_BYTES=$((500 * 1024))  # 500KB

if ! command -v find >/dev/null 2>&1; then
  jq -n --arg r "$RAN_AT" '{detector:"scan-images", ran_at:$r, findings:[], errors:["find missing"], skipped:[]}'; exit 0
fi

for d in "${DIRS[@]}"; do
  full="$CWD/$d"
  [[ -d "$full" ]] || continue
  while IFS= read -r -d '' f; do
    size=$(stat -f%z "$f" 2>/dev/null || stat -c%s "$f" 2>/dev/null || echo 0)
    if (( size > THRESHOLD_BYTES )); then
      rel="${f#$CWD/}"
      kb=$((size / 1024))
      sev="baja"
      (( size > 2 * 1024 * 1024 )) && sev="media"
      add_finding "$(jq -n --arg file "$rel" --argjson kb "$kb" --arg sev "$sev" \
        '{slug:"oversized-image", severity:$sev, confidence:"alto",
          evidence:("imagen \($file) pesa \($kb)KB — considera WebP/AVIF o <picture>"),
          file:$file, line:null, url:null, needs_user_confirmation:false,
          meta:{size_kb:$kb}}')"
    fi
  done < <(find "$full" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" \) -print0 2>/dev/null)
done

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" \
  '{detector:"scan-images", ran_at:$r, findings:$f, errors:[], skipped:[]}'
