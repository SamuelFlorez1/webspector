#!/usr/bin/env bash
# scan-headers.sh <url>
# Chequea headers de seguridad en la URL pública.

set -uo pipefail

URL="${1:-}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
ERRORS="[]"
SKIPPED="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }
add_error()   { ERRORS=$(jq --arg e "$1" '. + [$e]' <<< "$ERRORS"); }

if [[ -z "$URL" ]]; then
  echo '{"detector":"scan-headers","error":"missing url arg"}'; exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  jq -n --arg r "$RAN_AT" '{detector:"scan-headers", ran_at:$r, findings:[], errors:["curl missing"], skipped:[]}'
  exit 0
fi

HEADERS=$(curl -sS -I -L --max-time 10 "$URL" 2>/dev/null || true)
if [[ -z "$HEADERS" ]]; then
  add_error "could not fetch headers from $URL"
  jq -n --arg r "$RAN_AT" --argjson e "$ERRORS" '{detector:"scan-headers", ran_at:$r, findings:[], errors:$e, skipped:[]}'
  exit 0
fi

has_header() {
  { echo "$HEADERS" | grep -qi "^$1:"; } && return 0 || return 1
}

mk() {
  local slug="$1" sev="$2" summary="$3"
  jq -n --arg slug "$slug" --arg sev "$sev" --arg sum "$summary" --arg url "$URL" \
    '{slug:$slug, severity:$sev, confidence:"alto",
      evidence:$sum, file:null, line:null, url:$url, needs_user_confirmation:false}'
}

has_header "content-security-policy" || add_finding "$(mk "missing-csp" "alta" "Content-Security-Policy ausente")"
has_header "strict-transport-security" || {
  if [[ "$URL" == https://* ]]; then
    add_finding "$(mk "missing-hsts" "alta" "Strict-Transport-Security ausente (HTTPS sin HSTS)")"
  fi
}
has_header "x-frame-options" || add_finding "$(mk "missing-xfo" "media" "X-Frame-Options ausente (clickjacking)")"
has_header "x-content-type-options" || add_finding "$(mk "missing-xcto" "media" "X-Content-Type-Options ausente (MIME sniffing)")"
has_header "referrer-policy" || add_finding "$(mk "missing-referrer-policy" "baja" "Referrer-Policy ausente")"
has_header "permissions-policy" || add_finding "$(mk "missing-permissions-policy" "baja" "Permissions-Policy ausente")"

# Header filtrador: Server/X-Powered-By revelando versión
SERVER=$(echo "$HEADERS" | grep -i "^server:" | head -1 | sed 's/\r$//' | cut -d: -f2- | sed 's/^ *//')
if [[ "$SERVER" =~ [0-9]+\.[0-9]+ ]]; then
  add_finding "$(jq -n --arg url "$URL" --arg s "$SERVER" \
    '{slug:"server-version-disclosed", severity:"baja", confidence:"alto",
      evidence:("Server header reveals version: \($s)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
fi
XPB=$(echo "$HEADERS" | grep -i "^x-powered-by:" | head -1 | sed 's/\r$//' | cut -d: -f2- | sed 's/^ *//')
if [[ -n "$XPB" ]]; then
  add_finding "$(jq -n --arg url "$URL" --arg s "$XPB" \
    '{slug:"x-powered-by-disclosed", severity:"baja", confidence:"alto",
      evidence:("X-Powered-By header reveals stack: \($s)"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
fi

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" --argjson e "$ERRORS" --argjson s "$SKIPPED" \
  '{detector:"scan-headers", ran_at:$r, findings:$f, errors:$e, skipped:$s}'
