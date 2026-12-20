#!/usr/bin/env bash
# scan-deps.sh
# Corre el auditor nativo del ecosistema detectado. Multi-stack.
# Read-only.

set -uo pipefail

CWD="$(pwd)"
RAN_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
FINDINGS="[]"
ERRORS="[]"
SKIPPED="[]"

add_finding() { FINDINGS=$(jq --argjson f "$1" '. + [$f]' <<< "$FINDINGS"); }
add_skipped() { SKIPPED=$(jq --arg s "$1" '. + [$s]' <<< "$SKIPPED"); }
add_error()   { ERRORS=$(jq --arg e "$1" '. + [$e]' <<< "$ERRORS"); }

mk_finding() {
  local pkg="$1" ver="$2" sev="$3" summary="$4" ecosystem="$5"
  jq -n --arg pkg "$pkg" --arg ver "$ver" --arg sev "$sev" --arg sum "$summary" --arg eco "$ecosystem" \
    '{slug:"vulnerable-dependency", severity:$sev, confidence:"alto",
      evidence:("\($eco): \($pkg)@\($ver) — \($sum)"),
      file:null, line:null, url:null, needs_user_confirmation:false,
      meta:{package:$pkg, version:$ver, ecosystem:$eco, summary:$sum}}'
}

normalize_sev() {
  case "$(echo "$1" | tr '[:upper:]' '[:lower:]')" in
    critical|high) echo "alta" ;;
    moderate|medium) echo "media" ;;
    low|info) echo "baja" ;;
    *) echo "media" ;;
  esac
}

# --- npm / yarn / pnpm ---
if [[ -f "$CWD/package.json" ]]; then
  if [[ -f "$CWD/pnpm-lock.yaml" ]] && command -v pnpm >/dev/null 2>&1; then
    OUT=$(cd "$CWD" && pnpm audit --json 2>/dev/null || true)
    if [[ -n "$OUT" ]]; then
      while IFS= read -r v; do
        [[ -z "$v" ]] && continue
        pkg=$(echo "$v" | jq -r '.name // empty')
        ver=$(echo "$v" | jq -r '.version // "?"')
        sev=$(echo "$v" | jq -r '.severity // "medium"')
        sum=$(echo "$v" | jq -r '.title // .url // "vulnerability"')
        [[ -z "$pkg" ]] && continue
        f=$(mk_finding "$pkg" "$ver" "$(normalize_sev "$sev")" "$sum" "pnpm")
        add_finding "$f"
      done < <(echo "$OUT" | jq -c '.advisories[]? // .vulnerabilities[]? // empty' 2>/dev/null)
    fi
  elif [[ -f "$CWD/package-lock.json" ]] && command -v npm >/dev/null 2>&1; then
    OUT=$(cd "$CWD" && npm audit --json 2>/dev/null || true)
    if [[ -n "$OUT" ]]; then
      while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        pkg=$(echo "$line" | jq -r '.key // empty')
        sev=$(echo "$line" | jq -r '.value.severity // "medium"')
        sum=$(echo "$line" | jq -r '.value.via[0].title // .value.via[0] // "vulnerability"' | head -c 200)
        [[ -z "$pkg" ]] && continue
        f=$(mk_finding "$pkg" "?" "$(normalize_sev "$sev")" "$sum" "npm")
        add_finding "$f"
      done < <(echo "$OUT" | jq -c '.vulnerabilities // {} | to_entries[]?' 2>/dev/null)
    fi
  elif [[ -f "$CWD/yarn.lock" ]] && command -v yarn >/dev/null 2>&1; then
    add_skipped "yarn audit parser not implemented in v1 — use npm/pnpm or run 'yarn audit' manually"
  else
    add_skipped "package.json present but no npm/pnpm available or no lockfile"
  fi
fi

# --- composer (PHP) ---
if [[ -f "$CWD/composer.json" ]]; then
  if command -v composer >/dev/null 2>&1; then
    OUT=$(cd "$CWD" && composer audit --format=json 2>/dev/null || true)
    if [[ -n "$OUT" ]]; then
      while IFS= read -r v; do
        [[ -z "$v" ]] && continue
        pkg=$(echo "$v" | jq -r '.key // empty')
        sev=$(echo "$v" | jq -r '.value[0].severity // "medium"')
        sum=$(echo "$v" | jq -r '.value[0].title // "vulnerability"')
        [[ -z "$pkg" ]] && continue
        f=$(mk_finding "$pkg" "?" "$(normalize_sev "$sev")" "$sum" "composer")
        add_finding "$f"
      done < <(echo "$OUT" | jq -c '.advisories // {} | to_entries[]?' 2>/dev/null)
    fi
  else
    add_skipped "composer.json present but composer not installed"
  fi
fi

# --- pip ---
if [[ -f "$CWD/requirements.txt" || -f "$CWD/pyproject.toml" ]]; then
  if command -v pip-audit >/dev/null 2>&1; then
    OUT=$(cd "$CWD" && pip-audit --format json 2>/dev/null || true)
    if [[ -n "$OUT" ]]; then
      while IFS= read -r v; do
        [[ -z "$v" ]] && continue
        pkg=$(echo "$v" | jq -r '.name // empty')
        ver=$(echo "$v" | jq -r '.version // "?"')
        sum=$(echo "$v" | jq -r '[.vulns[]?.id] | join(", ")')
        [[ -z "$pkg" ]] && continue
        f=$(mk_finding "$pkg" "$ver" "media" "$sum" "pip")
        add_finding "$f"
      done < <(echo "$OUT" | jq -c '.dependencies[]? | select(.vulns | length > 0)' 2>/dev/null)
    fi
  else
    add_skipped "python project detected but pip-audit not installed (pipx install pip-audit)"
  fi
fi

# --- bundle (Ruby) ---
if [[ -f "$CWD/Gemfile" ]]; then
  if command -v bundle >/dev/null 2>&1; then
    OUT=$(cd "$CWD" && bundle audit check --format json 2>/dev/null || true)
    if [[ -n "$OUT" ]]; then
      add_skipped "ruby audit parser not implemented in v1 — run 'bundle audit check' manually"
    fi
  else
    add_skipped "Gemfile present but bundler-audit not installed"
  fi
fi

# --- go ---
if [[ -f "$CWD/go.mod" ]]; then
  if command -v govulncheck >/dev/null 2>&1; then
    OUT=$(cd "$CWD" && govulncheck -json ./... 2>/dev/null || true)
    if [[ -n "$OUT" ]]; then
      add_skipped "go vuln parser not implemented in v1 — run 'govulncheck ./...' manually"
    fi
  else
    add_skipped "go.mod present but govulncheck not installed"
  fi
fi

jq -n \
  --arg ran_at "$RAN_AT" \
  --argjson findings "$FINDINGS" \
  --argjson errors "$ERRORS" \
  --argjson skipped "$SKIPPED" \
  '{detector:"scan-deps", ran_at:$ran_at, findings:$findings, errors:$errors, skipped:$skipped}'
