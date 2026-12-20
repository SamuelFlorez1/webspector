#!/usr/bin/env bash
# scan-debug-mode.sh <url> [cwd]
# Detecta modo debug en código (grep) y stack traces visibles (probe URL 404).

set -uo pipefail

URL="${1:-}"
CWD="${2:-$(pwd)}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }

# --- grep en código ---
if command -v grep >/dev/null 2>&1; then
  EXCL=(--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.next --exclude-dir=dist --exclude-dir=build --exclude-dir=vendor --exclude-dir=.venv)
  # patrones peligrosos
  patterns=(
    "APP_DEBUG[[:space:]]*=[[:space:]]*true"
    "DEBUG[[:space:]]*=[[:space:]]*True"
    "WP_DEBUG[[:space:]]*,[[:space:]]*true"
    "display_errors[[:space:]]*=[[:space:]]*On"
    "NODE_TLS_REJECT_UNAUTHORIZED[[:space:]]*=[[:space:]]*['\"]?0"
  )
  for p in "${patterns[@]}"; do
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      file=$(echo "$line" | cut -d: -f1)
      lineno=$(echo "$line" | cut -d: -f2)
      # ignorar .env.example / docs
      [[ "$file" =~ \.example$|\.sample$ ]] && continue
      add_finding "$(jq -n --arg file "$file" --argjson line "$lineno" --arg ev "debug flag activo en $file:$lineno" \
        '{slug:"debug-mode-enabled", severity:"alta", confidence:"medio",
          evidence:$ev, file:$file, line:$line, url:null,
          needs_user_confirmation:true,
          question:("¿\($file) es código que corre en producción?")}')"
    done < <(grep -R -n -I -E "${EXCL[@]}" "$p" "$CWD" 2>/dev/null || true)
  done
fi

# --- probe URL inexistente para ver si devuelve stack trace ---
if command -v curl >/dev/null 2>&1 && [[ -n "$URL" ]]; then
  BASE="${URL%/}"
  PROBE="$BASE/__webspector_probe_$(date +%s)_nonexistent"
  BODY=$(curl -sS -L --max-time 7 "$PROBE" 2>/dev/null | head -c 5000 || true)
  # patrones de traza
  if echo "$BODY" | grep -qiE "stack trace|traceback|at [A-Za-z_]+\\.[A-Za-z_]+ \\(|in [A-Za-z/.]+:[0-9]+|Whoops|Symfony\\\\Component|django\\.|Error:[[:space:]]+at "; then
    add_finding "$(jq -n --arg url "$PROBE" \
      '{slug:"stacktrace-exposed", severity:"alta", confidence:"alto",
        evidence:("una URL inexistente devuelve una traza de error visible: \($url)"),
        file:null, line:null, url:$url, needs_user_confirmation:false}')"
  fi
fi

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" \
  '{detector:"scan-debug-mode", ran_at:$r, findings:$f, errors:[], skipped:[]}'
