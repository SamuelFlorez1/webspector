#!/usr/bin/env bash
# scan-secrets.sh
# Busca patrones de secretos en el cwd + verifica higiene de .env
# Read-only. No pega el valor del secreto en la salida — solo file:line + tipo.

set -uo pipefail

CWD="$(pwd)"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
ERRORS="[]"
SKIPPED="[]"

add_finding() {
  FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS")
}
add_skipped() {
  SKIPPED=$(jq --arg s "$1" '. + [$s]' <<< "$SKIPPED")
}

# Patrones (regex extendido). type:regex
declare -a PATTERNS=(
  "aws-access-key:AKIA[0-9A-Z]{16}"
  "aws-secret-key:aws_secret_access_key[\"'[:space:]]*[:=][\"'[:space:]]*[A-Za-z0-9/+=]{40}"
  "stripe-live:sk_live_[0-9a-zA-Z]{24,}"
  "stripe-test:sk_test_[0-9a-zA-Z]{24,}"
  "github-pat:ghp_[A-Za-z0-9]{36,}"
  "github-oauth:gho_[A-Za-z0-9]{36,}"
  "openai-key:sk-(proj-)?[A-Za-z0-9_-]{32,}"
  "google-api:AIza[0-9A-Za-z_-]{35}"
  "slack-token:xox[baprs]-[A-Za-z0-9-]{10,}"
  "private-key-header:-----BEGIN (RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----"
  "jwt-secret-hardcoded:(JWT_SECRET|jwtSecret|SECRET_KEY)[\"'[:space:]]*[:=][\"'[:space:]]*[\"'][A-Za-z0-9_@!#%+=-]{16,}[\"']"
)

EXCLUDE_DIRS=(node_modules .git .next dist build out .venv venv __pycache__ vendor .cache coverage)
EXCL_ARGS=()
for d in "${EXCLUDE_DIRS[@]}"; do
  EXCL_ARGS+=(--exclude-dir="$d")
done

if ! command -v grep >/dev/null 2>&1; then
  add_skipped "grep not available"
else
  for p in "${PATTERNS[@]}"; do
    type="${p%%:*}"
    rx="${p#*:}"
    # grep -n -R -E con excludes
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      file=$(echo "$line" | cut -d: -f1)
      lineno=$(echo "$line" | cut -d: -f2)
      # filtrar archivos ejemplo
      if [[ "$file" =~ \.example$|\.sample$|example\.|\.md$ ]]; then
        sev="media"; conf="medio"
      else
        sev="alta"; conf="medio"
      fi
      f=$(jq -n \
        --arg slug "exposed-secret" \
        --arg type "$type" \
        --arg sev "$sev" --arg conf "$conf" \
        --arg file "$file" --argjson line "$lineno" \
        --arg evidence "pattern $type in $file:$lineno" \
        '{slug:$slug, severity:$sev, confidence:$conf, evidence:$evidence, file:$file, line:$line, url:null, needs_user_confirmation:true, question:("¿el \($type) en \($file):\($line) es real o ejemplo?"), meta:{pattern_type:$type}}')
      add_finding "$f"
    done < <(grep -R -n -I -E "${EXCL_ARGS[@]}" "$rx" "$CWD" 2>/dev/null || true)
  done
fi

# Higiene de .env: ¿está en git?
if [[ -d "$CWD/.git" ]] && [[ -f "$CWD/.env" ]]; then
  if git -C "$CWD" ls-files --error-unmatch .env >/dev/null 2>&1; then
    f=$(jq -n '{slug:"env-file-tracked-in-git", severity:"alta", confidence:"alto", evidence:".env is tracked by git", file:".env", line:null, url:null, needs_user_confirmation:false}')
    add_finding "$f"
  fi
fi

# ¿Hay .env sin .env.example?
if [[ -f "$CWD/.env" ]] && [[ ! -f "$CWD/.env.example" ]] && [[ ! -f "$CWD/.env.sample" ]]; then
  f=$(jq -n '{slug:"env-missing-example", severity:"baja", confidence:"alto", evidence:".env exists but no .env.example as template", file:".env", line:null, url:null, needs_user_confirmation:false}')
  add_finding "$f"
fi

jq -n \
  --arg ran_at "$RAN_AT" \
  --argjson findings "$FINDINGS" \
  --argjson errors "$ERRORS" \
  --argjson skipped "$SKIPPED" \
  '{detector:"scan-secrets", ran_at:$ran_at, findings:$findings, errors:$errors, skipped:$skipped}'
