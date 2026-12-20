#!/usr/bin/env bash
# stacks/nextjs.sh <url> [cwd]
# Chequeos específicos de Next.js.

set -uo pipefail

URL="${1:-}"
CWD="${2:-$(pwd)}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
SKIPPED="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }
add_skipped() { SKIPPED=$(jq --arg s "$1" '. + [$s]' <<< "$SKIPPED"); }

# 1) Headers en next.config vs URL — detectar divergencia (declarados en config pero ausentes en URL)
NEXT_CFG=""
for f in next.config.js next.config.mjs next.config.ts; do
  [[ -f "$CWD/$f" ]] && NEXT_CFG="$CWD/$f"
done
if [[ -n "$NEXT_CFG" ]]; then
  if grep -qE "headers\s*\(" "$NEXT_CFG" 2>/dev/null; then
    # tiene config de headers → chequear que lleguen a la URL
    HDRS=$(curl -sS -I -L --max-time 7 "$URL" 2>/dev/null || true)
    if grep -qE "Content-Security-Policy|Strict-Transport-Security" "$NEXT_CFG" 2>/dev/null; then
      if ! echo "$HDRS" | grep -qi "content-security-policy\|strict-transport-security"; then
        add_finding "$(jq -n --arg file "${NEXT_CFG#$CWD/}" --arg url "$URL" \
          '{slug:"nextjs-headers-config-mismatch", severity:"alta", confidence:"medio",
            evidence:("next.config declara headers de seguridad pero la URL no los devuelve"),
            file:$file, line:null, url:$url, needs_user_confirmation:true,
            question:"¿este deployment realmente usa next.config con los headers?"}')"
      fi
    fi
  fi
fi

# 2) middleware.ts como frontera de auth (anti-patrón; CVE bypasses 2026)
MW=""
for f in middleware.ts middleware.js src/middleware.ts src/middleware.js; do
  [[ -f "$CWD/$f" ]] && MW="$f"
done
if [[ -n "$MW" ]]; then
  if grep -qE "auth|session|token|jwt|cookie.*auth|redirect.*login" "$CWD/$MW" 2>/dev/null; then
    add_finding "$(jq -n --arg file "$MW" \
      '{slug:"nextjs-middleware-as-auth", severity:"alta", confidence:"medio",
        evidence:("\($file) parece usarse para autenticación/autorización; en 2026 se publicaron CVEs de bypass de middleware de Next"),
        file:$file, line:null, url:null, needs_user_confirmation:true,
        question:"¿este middleware es tu única frontera de auth, o también revisas sesión dentro de cada ruta/handler?"}')"
  fi
fi

# 3) Versión de Next vs últimas CVEs conocidas
if [[ -f "$CWD/package.json" ]] && command -v jq >/dev/null 2>&1; then
  NV=$(jq -r '.dependencies.next // .devDependencies.next // empty' "$CWD/package.json" 2>/dev/null | sed 's/[^0-9.]*//')
  if [[ -n "$NV" ]]; then
    MAJOR=$(echo "$NV" | cut -d. -f1)
    MINOR=$(echo "$NV" | cut -d. -f2)
    # 14.x < 14.2.25, 15.x < 15.2.3 son vulnerables a CVEs públicas (middleware bypass, image optimizer). Guía conservadora.
    needs_update=0
    reason=""
    if [[ "$MAJOR" == "14" ]] && (( MINOR < 2 )); then
      needs_update=1; reason="Next 14 < 14.2 tiene CVEs de middleware bypass e image optimizer"
    elif [[ "$MAJOR" == "15" ]] && (( MINOR < 2 )); then
      needs_update=1; reason="Next 15 < 15.2 tiene CVEs públicas"
    elif (( MAJOR < 14 )); then
      needs_update=1; reason="Next < 14 está fuera de soporte"
    fi
    if (( needs_update == 1 )); then
      add_finding "$(jq -n --arg v "$NV" --arg r "$reason" \
        '{slug:"nextjs-outdated-cve", severity:"alta", confidence:"medio",
          evidence:("versión de Next \($v): \($r)"),
          file:"package.json", line:null, url:null, needs_user_confirmation:false,
          meta:{detected_version:$v}}')"
    fi
  fi
fi

# 4) NEXT_PUBLIC_* que parecen sensibles
if [[ -f "$CWD/.env" || -f "$CWD/.env.local" || -f "$CWD/.env.production" ]]; then
  for envf in .env .env.local .env.production; do
    [[ -f "$CWD/$envf" ]] || continue
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      keyname=$(echo "$line" | cut -d= -f1 | tr -d ' ')
      if echo "$keyname" | grep -qE "^NEXT_PUBLIC_.*(SECRET|KEY|TOKEN|PASSWORD|PRIVATE)"; then
        add_finding "$(jq -n --arg file "$envf" --arg k "$keyname" \
          '{slug:"nextjs-public-env-sensitive", severity:"alta", confidence:"medio",
            evidence:("variable \($k) en \($file) empieza por NEXT_PUBLIC_ (se expone al navegador) y su nombre sugiere valor secreto"),
            file:$file, line:null, url:null, needs_user_confirmation:true,
            question:("¿\($k) debería ser pública? si no, quítale el prefijo NEXT_PUBLIC_")}')"
      fi
    done < <(grep -E "^NEXT_PUBLIC_" "$CWD/$envf" 2>/dev/null || true)
  done
fi

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" --argjson s "$SKIPPED" \
  '{detector:"stacks/nextjs", ran_at:$r, findings:$f, errors:[], skipped:$s}'
