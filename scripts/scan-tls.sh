#!/usr/bin/env bash
# scan-tls.sh <url>
# Chequea TLS: protocolos obsoletos habilitados + expiración de cert.

set -uo pipefail

URL="${1:-}"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
SKIPPED="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }
add_skipped() { SKIPPED=$(jq --arg s "$1" '. + [$s]' <<< "$SKIPPED"); }

if [[ -z "$URL" ]]; then
  echo '{"detector":"scan-tls","error":"missing url arg"}'; exit 1
fi
if [[ "$URL" != https://* ]]; then
  jq -n --arg r "$RAN_AT" --arg u "$URL" \
    '{detector:"scan-tls", ran_at:$r, findings:[{slug:"no-https", severity:"alta", confidence:"alto", evidence:"la URL no usa HTTPS", file:null, line:null, url:$u, needs_user_confirmation:false}], errors:[], skipped:[]}'
  exit 0
fi
if ! command -v openssl >/dev/null 2>&1; then
  jq -n --arg r "$RAN_AT" '{detector:"scan-tls", ran_at:$r, findings:[], errors:["openssl missing"], skipped:[]}'; exit 0
fi

# extraer host:port
host=$(echo "$URL" | sed -E 's#^https?://##; s#/.*$##; s#:.*$##')
port=443

# --- protocolos obsoletos ---
for proto in tls1 tls1_1; do
  OUT=$(echo "" | openssl s_client -connect "$host:$port" -servername "$host" -"$proto" 2>&1 </dev/null || true)
  if echo "$OUT" | grep -qE "CONNECTED|Protocol *:"; then
    # verificar que no sea solo "CONNECTED" + error
    if echo "$OUT" | grep -qE "Protocol *: TLSv1(\.1)?[^.]"; then
      case "$proto" in
        tls1) label="TLSv1.0" ;;
        tls1_1) label="TLSv1.1" ;;
      esac
      add_finding "$(jq -n --arg url "$URL" --arg p "$label" \
        '{slug:"weak-tls", severity:"alta", confidence:"alto",
          evidence:("servidor acepta protocolo obsoleto \($p)"),
          file:null, line:null, url:$url, needs_user_confirmation:false}')"
    fi
  fi
done

# --- expiración cert ---
CERT=$(echo "" | openssl s_client -connect "$host:$port" -servername "$host" 2>/dev/null </dev/null | openssl x509 -noout -enddate 2>/dev/null || true)
if [[ -n "$CERT" ]]; then
  enddate=$(echo "$CERT" | sed 's/notAfter=//')
  if command -v date >/dev/null 2>&1; then
    # macOS date vs GNU date
    end_epoch=$(date -j -f "%b %d %H:%M:%S %Y %Z" "$enddate" +%s 2>/dev/null || date -d "$enddate" +%s 2>/dev/null || echo 0)
    now_epoch=$(date +%s)
    if [[ "$end_epoch" != "0" ]]; then
      days=$(( (end_epoch - now_epoch) / 86400 ))
      if (( days < 0 )); then
        add_finding "$(jq -n --arg url "$URL" --arg d "$days" \
          '{slug:"cert-expired", severity:"alta", confidence:"alto", evidence:("certificado expirado hace \($d) días"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
      elif (( days < 14 )); then
        add_finding "$(jq -n --arg url "$URL" --argjson d "$days" \
          '{slug:"cert-expiring-soon", severity:"media", confidence:"alto", evidence:("certificado expira en \($d) días"), file:null, line:null, url:$url, needs_user_confirmation:false}')"
      fi
    else
      add_skipped "could not parse cert expiration date"
    fi
  fi
else
  add_skipped "could not read certificate"
fi

jq -n --arg r "$RAN_AT" --argjson f "$FINDINGS" --argjson s "$SKIPPED" \
  '{detector:"scan-tls", ran_at:$r, findings:$f, errors:[], skipped:$s}'
