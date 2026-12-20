#!/usr/bin/env bash
# scan-exposures.sh <url>
# Prueba URLs que NUNCA deberían estar accesibles públicamente.

set -uo pipefail

URL="${1:-}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
ERRORS="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }

if [[ -z "$URL" ]]; then
  echo '{"detector":"scan-exposures","error":"missing url arg"}'; exit 1
fi
if ! command -v curl >/dev/null 2>&1; then
  jq -n --arg r "$RAN_AT" '{detector:"scan-exposures", ran_at:$r, findings:[], errors:["curl missing"], skipped:[]}'; exit 0
fi

BASE="${URL%/}"

# path:severity:summary
PATHS=(
  ".env:alta:archivo de variables de entorno expuesto"
  ".env.local:alta:archivo de variables de entorno expuesto"
  ".env.production:alta:archivo de variables de entorno de producción expuesto"
  ".git/config:alta:configuración de git expuesta (el repo entero puede ser clonable)"
  ".git/HEAD:alta:repo git expuesto"
  ".DS_Store:media:archivo de macOS expuesto (lista archivos del directorio)"
  "backup.zip:alta:backup público"
  "backup.sql:alta:dump SQL público"
  "dump.sql:alta:dump SQL público"
  ".svn/entries:alta:repo SVN expuesto"
  "wp-config.php.bak:alta:backup de wp-config expuesto"
  "wp-config.php.old:alta:backup de wp-config expuesto"
  "config.php.bak:alta:backup de config PHP expuesto"
  "storage/logs/laravel.log:alta:log de Laravel expuesto"
  ".well-known/security.txt:info:security.txt (informativo, no un problema)"
  "phpinfo.php:alta:phpinfo() expuesto"
  "server-status:media:mod_status de Apache expuesto"
)

for entry in "${PATHS[@]}"; do
  path="${entry%%:*}"
  rest="${entry#*:}"
  sev="${rest%%:*}"
  summary="${rest#*:}"
  full="$BASE/$path"
  code=$(curl -sS -o /dev/null -w "%{http_code}" -L --max-time 7 "$full" 2>/dev/null || echo "000")
  # 200 claro; 206/203 posibles; 403 a veces indica que existe pero bloqueado (nota)
  if [[ "$code" == "200" ]]; then
    if [[ "$sev" == "info" ]]; then
      continue
    fi
    add_finding "$(jq -n --arg url "$full" --arg sev "$sev" --arg sum "$summary" --arg code "$code" \
      '{slug:"public-exposure", severity:$sev, confidence:"alto",
        evidence:("\($sum) — HTTP \($code) en \($url)"),
        file:null, line:null, url:$url, needs_user_confirmation:false,
        meta:{http_code:$code}}')"
  fi
done

# Source maps (.js.map) — probar un par de rutas comunes y leer HTML de la raíz
HTML=$(curl -sS -L --max-time 10 "$URL" 2>/dev/null || true)
JS_URLS=$(echo "$HTML" | grep -oE 'src="[^"]+\.js"' | head -5 | sed 's/src="//; s/"//' || true)
for js in $JS_URLS; do
  case "$js" in
    http*) map="${js}.map" ;;
    /*) map="${BASE}${js}.map" ;;
    *) map="${BASE}/${js}.map" ;;
  esac
  code=$(curl -sS -o /dev/null -w "%{http_code}" -L --max-time 5 "$map" 2>/dev/null || echo "000")
  if [[ "$code" == "200" ]]; then
    add_finding "$(jq -n --arg url "$map" \
      '{slug:"source-map-exposed", severity:"media", confidence:"alto",
        evidence:("source map accesible: \($url) — expone código fuente original"),
        file:null, line:null, url:$url, needs_user_confirmation:false}')"
    break
  fi
done

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" \
  '{detector:"scan-exposures", ran_at:$r, findings:$f, errors:[], skipped:[]}'
