#!/usr/bin/env bash
# scan-perf.sh <url>
# Mide performance con Lighthouse local si existe, cae a PageSpeed Insights.
# Nunca inventa números: si no puede medir, lo dice.

set -uo pipefail

URL="${1:-}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
ERRORS="[]"
SKIPPED="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }
add_error()   { ERRORS=$(jq --arg e "$1" '. + [$e]' <<< "$ERRORS"); }
add_skipped() { SKIPPED=$(jq --arg s "$1" '. + [$s]' <<< "$SKIPPED"); }

if [[ -z "$URL" ]]; then
  echo '{"detector":"scan-perf","error":"missing url arg"}'; exit 1
fi

emit_metrics() {
  local lcp="$1" cls="$2" inp="$3" score="$4" source="$5"
  # LCP > 2.5s = alta; 2.5-4s = media; <2.5s nada
  if [[ -n "$lcp" ]] && [[ "$lcp" != "null" ]]; then
    lcp_ms=$(printf "%.0f" "$lcp" 2>/dev/null || echo 0)
    if (( lcp_ms > 4000 )); then
      add_finding "$(jq -n --arg url "$URL" --argjson v "$lcp_ms" --arg src "$source" '{slug:"slow-lcp", severity:"alta", confidence:"alto", evidence:("LCP = \($v)ms (debería ser <2500ms) — fuente: \($src)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
    elif (( lcp_ms > 2500 )); then
      add_finding "$(jq -n --arg url "$URL" --argjson v "$lcp_ms" --arg src "$source" '{slug:"slow-lcp", severity:"media", confidence:"alto", evidence:("LCP = \($v)ms (debería ser <2500ms) — fuente: \($src)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
    fi
  fi
  if [[ -n "$cls" ]] && [[ "$cls" != "null" ]]; then
    cls_bad=$(awk -v v="$cls" 'BEGIN{print (v>0.1)?1:0}')
    if [[ "$cls_bad" == "1" ]]; then
      cls_very=$(awk -v v="$cls" 'BEGIN{print (v>0.25)?1:0}')
      sev=$([[ "$cls_very" == "1" ]] && echo "alta" || echo "media")
      add_finding "$(jq -n --arg url "$URL" --arg v "$cls" --arg sev "$sev" --arg src "$source" '{slug:"high-cls", severity:$sev, confidence:"alto", evidence:("CLS = \($v) (debería ser <0.1) — fuente: \($src)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
    fi
  fi
  if [[ -n "$inp" ]] && [[ "$inp" != "null" ]]; then
    inp_ms=$(printf "%.0f" "$inp" 2>/dev/null || echo 0)
    if (( inp_ms > 500 )); then
      add_finding "$(jq -n --arg url "$URL" --argjson v "$inp_ms" --arg src "$source" '{slug:"slow-inp", severity:"alta", confidence:"alto", evidence:("INP = \($v)ms (debería ser <200ms) — fuente: \($src)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
    elif (( inp_ms > 200 )); then
      add_finding "$(jq -n --arg url "$URL" --argjson v "$inp_ms" --arg src "$source" '{slug:"slow-inp", severity:"media", confidence:"alto", evidence:("INP = \($v)ms (debería ser <200ms) — fuente: \($src)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
    fi
  fi
}

SOURCE=""
LCP=""; CLS=""; INP=""; SCORE=""

# --- Lighthouse local ---
if command -v lighthouse >/dev/null 2>&1; then
  TMP=$(mktemp)
  if lighthouse "$URL" --quiet --chrome-flags="--headless" --output=json --output-path="$TMP" --only-categories=performance >/dev/null 2>&1; then
    SOURCE="lighthouse-local"
    LCP=$(jq -r '.audits["largest-contentful-paint"].numericValue // empty' "$TMP")
    CLS=$(jq -r '.audits["cumulative-layout-shift"].numericValue // empty' "$TMP")
    INP=$(jq -r '.audits["interaction-to-next-paint"].numericValue // empty' "$TMP")
    SCORE=$(jq -r '.categories.performance.score // empty' "$TMP")
  fi
  rm -f "$TMP"
fi

# --- PSI fallback ---
if [[ -z "$SOURCE" ]] && command -v curl >/dev/null 2>&1; then
  PSI_URL="https://www.googleapis.com/pagespeedonline/v5/runPagespeed?url=$URL&strategy=mobile&category=performance"
  [[ -n "${PSI_API_KEY:-}" ]] && PSI_URL="${PSI_URL}&key=${PSI_API_KEY}"
  RESP=$(curl -sS --max-time 25 "$PSI_URL" 2>/dev/null || true)
  if [[ -n "$RESP" ]]; then
    if echo "$RESP" | jq -e '.error' >/dev/null 2>&1; then
      err=$(echo "$RESP" | jq -r '.error.message // "unknown PSI error"')
      add_error "PageSpeed Insights: $err"
      add_skipped "performance no medida — exporta PSI_API_KEY o instala lighthouse"
    else
      SOURCE="pagespeed-insights"
      LCP=$(echo "$RESP" | jq -r '.lighthouseResult.audits["largest-contentful-paint"].numericValue // empty')
      CLS=$(echo "$RESP" | jq -r '.lighthouseResult.audits["cumulative-layout-shift"].numericValue // empty')
      INP=$(echo "$RESP" | jq -r '.loadingExperience.metrics.INTERACTION_TO_NEXT_PAINT_MS.percentile // empty')
      SCORE=$(echo "$RESP" | jq -r '.lighthouseResult.categories.performance.score // empty')
    fi
  else
    add_error "no response from PageSpeed Insights"
  fi
fi

if [[ -n "$SOURCE" ]]; then
  emit_metrics "$LCP" "$CLS" "$INP" "$SCORE" "$SOURCE"
else
  add_skipped "no se pudo medir performance (ni lighthouse local ni PSI respondieron)"
fi

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" --argjson e "$ERRORS" --argjson s "$SKIPPED" --arg src "$SOURCE" --arg lcp "$LCP" --arg cls "$CLS" --arg inp "$INP" --arg sc "$SCORE" \
  '{detector:"scan-perf", ran_at:$r, findings:$f, errors:$e, skipped:$s, meta:{source:$src, lcp_ms:$lcp, cls:$cls, inp_ms:$inp, score:$sc}}'
