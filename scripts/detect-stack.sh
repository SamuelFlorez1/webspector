#!/usr/bin/env bash
# detect-stack.sh <url>
# Detecta el stack del proyecto cruzando archivos locales (cwd) + headers/HTML de la URL.
# Lee desde el cwd actual (donde se invoque).

set -uo pipefail

URL="${1:-}"
CWD="$(pwd)"

if [[ -z "$URL" ]]; then
  echo '{"detector":"detect-stack","error":"missing url arg"}' >&2
  exit 1
fi

# --- señales locales ---
has_file() { [[ -e "$CWD/$1" ]] && echo 1 || echo 0; }
read_json_field() {
  local f="$1" k="$2"
  [[ -f "$CWD/$f" ]] || { echo ""; return; }
  jq -r --arg k "$k" '.[$k] // empty, .dependencies[$k] // empty, .devDependencies[$k] // empty' "$CWD/$f" 2>/dev/null | grep -v '^$' | head -1
}

HAS_PACKAGE_JSON=$(has_file package.json)
HAS_COMPOSER=$(has_file composer.json)
HAS_WP_CONFIG=$(has_file wp-config.php)
HAS_WP_INCLUDES=$(has_file wp-includes)
HAS_NEXT_CONFIG="0"
for f in next.config.js next.config.mjs next.config.ts; do
  [[ -f "$CWD/$f" ]] && HAS_NEXT_CONFIG=1
done
HAS_REQUIREMENTS=$(has_file requirements.txt)
HAS_PYPROJECT=$(has_file pyproject.toml)
HAS_GOMOD=$(has_file go.mod)
HAS_GEMFILE=$(has_file Gemfile)
HAS_MANAGE_PY=$(has_file manage.py)

NEXT_VERSION=""
PKG_MGR=""
if [[ "$HAS_PACKAGE_JSON" == "1" ]]; then
  NEXT_VERSION=$(read_json_field package.json next)
  [[ -f "$CWD/pnpm-lock.yaml" ]] && PKG_MGR="pnpm"
  [[ -f "$CWD/yarn.lock" ]] && PKG_MGR="yarn"
  [[ -f "$CWD/package-lock.json" ]] && PKG_MGR="${PKG_MGR:-npm}"
  PKG_MGR="${PKG_MGR:-npm}"
fi

# --- señales remotas ---
HEADERS=""
if command -v curl >/dev/null 2>&1; then
  HEADERS=$(curl -sS -I -L --max-time 10 "$URL" 2>/dev/null || true)
fi

HTML=""
if command -v curl >/dev/null 2>&1; then
  HTML=$(curl -sS -L --max-time 10 "$URL" 2>/dev/null | head -c 20000 || true)
fi

grep_header() {
  { echo "$HEADERS" | grep -i "^$1:" | head -1 | sed 's/\r$//' | cut -d: -f2- | sed 's/^ *//'; } || true
}
grep_html() {
  echo "$HTML" | grep -iE "$1" | head -1 || true
}

SERVER=$(grep_header "server")
XPB=$(grep_header "x-powered-by")

# --- decidir stack ---
STACK="unknown"

if [[ "$HAS_WP_CONFIG" == "1" || "$HAS_WP_INCLUDES" == "1" ]]; then
  STACK="wordpress"
elif [[ -n "$(grep_html 'wp-content|wp-includes|/wp-json/')" ]]; then
  STACK="wordpress"
elif [[ "$HAS_NEXT_CONFIG" == "1" || -n "$NEXT_VERSION" ]]; then
  STACK="nextjs"
elif [[ -n "$(grep_html '/_next/')" ]]; then
  STACK="nextjs"
elif [[ "$HAS_MANAGE_PY" == "1" ]]; then
  STACK="django"
elif [[ "$HAS_GEMFILE" == "1" ]]; then
  STACK="rails"
elif [[ "$HAS_GOMOD" == "1" ]]; then
  STACK="go"
elif [[ "$HAS_COMPOSER" == "1" ]]; then
  STACK="php"
elif [[ "$HAS_PACKAGE_JSON" == "1" ]]; then
  STACK="node"
elif [[ "$HAS_REQUIREMENTS" == "1" || "$HAS_PYPROJECT" == "1" ]]; then
  STACK="python"
fi

# salida JSON
jq -n \
  --arg url "$URL" \
  --arg cwd "$CWD" \
  --arg stack "$STACK" \
  --arg server "$SERVER" \
  --arg xpb "$XPB" \
  --arg next_version "$NEXT_VERSION" \
  --arg pkg_mgr "$PKG_MGR" \
  --argjson signals_local "{\"package_json\":$HAS_PACKAGE_JSON,\"composer_json\":$HAS_COMPOSER,\"wp_config\":$HAS_WP_CONFIG,\"next_config\":$HAS_NEXT_CONFIG,\"requirements\":$HAS_REQUIREMENTS,\"pyproject\":$HAS_PYPROJECT,\"go_mod\":$HAS_GOMOD,\"gemfile\":$HAS_GEMFILE,\"manage_py\":$HAS_MANAGE_PY}" \
  '{detector:"detect-stack", url:$url, cwd:$cwd, stack:$stack, server:$server, x_powered_by:$xpb, next_version:$next_version, pkg_manager:$pkg_mgr, signals_local:$signals_local}'
