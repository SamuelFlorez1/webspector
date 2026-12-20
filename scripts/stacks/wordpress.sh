#!/usr/bin/env bash
# stacks/wordpress.sh <url> [cwd]
# Chequeos específicos de WordPress.

set -uo pipefail

URL="${1:-}"
CWD="${2:-$(pwd)}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
SKIPPED="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }
add_skipped() { SKIPPED=$(jq --arg s "$1" '. + [$s]' <<< "$SKIPPED"); }

BASE="${URL%/}"

# 1) Versión de WP core (leer wp-includes/version.php si existe, o /readme.html)
WP_VERSION=""
if [[ -f "$CWD/wp-includes/version.php" ]]; then
  WP_VERSION=$(grep -E "^\\\$wp_version\s*=" "$CWD/wp-includes/version.php" | head -1 | sed -E "s/.*=\s*'([^']+)'.*/\1/")
fi
if [[ -z "$WP_VERSION" ]] && command -v curl >/dev/null 2>&1; then
  README=$(curl -sS -L --max-time 7 "$BASE/readme.html" 2>/dev/null | head -c 10000 || true)
  WP_VERSION=$(echo "$README" | grep -oE "Version [0-9]+\.[0-9]+(\.[0-9]+)?" | head -1 | sed 's/Version //')
  if [[ -n "$WP_VERSION" ]]; then
    # readme.html accesible es en sí mismo un leak de versión
    add_finding "$(jq -n --arg url "$BASE/readme.html" --arg v "$WP_VERSION" \
      '{slug:"wp-readme-exposed", severity:"baja", confidence:"alto",
        evidence:("/readme.html accesible y revela versión de WP: \($v)"),
        file:null, line:null, url:$url, needs_user_confirmation:false}')"
  fi
fi
if [[ -n "$WP_VERSION" ]]; then
  MAJOR=$(echo "$WP_VERSION" | cut -d. -f1)
  MINOR=$(echo "$WP_VERSION" | cut -d. -f2)
  # WP < 6.4 fuera de soporte conservador
  if (( MAJOR < 6 )) || { (( MAJOR == 6 )) && (( MINOR < 4 )); }; then
    add_finding "$(jq -n --arg v "$WP_VERSION" \
      '{slug:"wp-outdated-core", severity:"alta", confidence:"alto",
        evidence:("WordPress \($v) está desactualizado"),
        file:"wp-includes/version.php", line:null, url:null, needs_user_confirmation:false,
        meta:{detected_version:$v}}')"
  fi
fi

# 2) wp-config.php accesible por URL (backups)
if command -v curl >/dev/null 2>&1; then
  for path in wp-config.php.bak wp-config.php.old wp-config.php.swp wp-config.php~ wp-config.php.save; do
    code=$(curl -sS -o /dev/null -w "%{http_code}" -L --max-time 5 "$BASE/$path" 2>/dev/null || echo "000")
    if [[ "$code" == "200" ]]; then
      add_finding "$(jq -n --arg url "$BASE/$path" \
        '{slug:"wp-config-backup-exposed", severity:"alta", confidence:"alto",
          evidence:("backup de wp-config accesible: \($url)"),
          file:null, line:null, url:$url, needs_user_confirmation:false}')"
    fi
  done
fi

# 3) xmlrpc.php abierto
if command -v curl >/dev/null 2>&1; then
  code=$(curl -sS -o /dev/null -w "%{http_code}" -L --max-time 5 "$BASE/xmlrpc.php" 2>/dev/null || echo "000")
  # 200 o 405 (Method Not Allowed) significan que existe; 403/404 ya está bloqueado
  if [[ "$code" == "200" || "$code" == "405" ]]; then
    add_finding "$(jq -n --arg url "$BASE/xmlrpc.php" --arg code "$code" \
      '{slug:"wp-xmlrpc-open", severity:"media", confidence:"alto",
        evidence:("/xmlrpc.php accesible (HTTP \($code)) — vector de DDoS y bruteforce"),
        file:null, line:null, url:$url, needs_user_confirmation:false,
        meta:{http_code:$code}}')"
  fi
fi

# 4) WP_DEBUG habilitado en wp-config.php + log accesible
if [[ -f "$CWD/wp-config.php" ]]; then
  if grep -qE "define\s*\(\s*['\"]WP_DEBUG['\"]\s*,\s*true" "$CWD/wp-config.php" 2>/dev/null; then
    add_finding "$(jq -n \
      '{slug:"wp-debug-enabled", severity:"alta", confidence:"alto",
        evidence:("WP_DEBUG=true en wp-config.php"),
        file:"wp-config.php", line:null, url:null, needs_user_confirmation:true,
        question:"¿este wp-config.php es el que corre en producción?"}')"
  fi
fi
if command -v curl >/dev/null 2>&1; then
  code=$(curl -sS -o /dev/null -w "%{http_code}" -L --max-time 5 "$BASE/wp-content/debug.log" 2>/dev/null || echo "000")
  if [[ "$code" == "200" ]]; then
    add_finding "$(jq -n --arg url "$BASE/wp-content/debug.log" \
      '{slug:"wp-debug-log-exposed", severity:"alta", confidence:"alto",
        evidence:("log de debug de WP accesible: \($url)"),
        file:null, line:null, url:$url, needs_user_confirmation:false}')"
  fi
fi

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" --argjson s "$SKIPPED" --arg wpv "$WP_VERSION" \
  '{detector:"stacks/wordpress", ran_at:$r, findings:$f, errors:[], skipped:$s, meta:{wp_version:$wpv}}'
