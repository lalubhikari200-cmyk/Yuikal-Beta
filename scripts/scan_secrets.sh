#!/bin/bash
# scan_secrets.sh - Scan for accidentally committed secrets
# Reports only filename:line + category, never exposed values
# Exits 1 if secrets found, 0 if clean

set -o pipefail

FOUND=0

# Helper function: report a match without exposing the secret value
report_match() {
  local filepath="$1"
  local lineno="$2"
  local category="$3"
  echo "Potential $category detected (file:line): ${filepath}:${lineno}"
  FOUND=1
}

# Helper function: check a directory/file for a regex pattern
# Uses single-quoted patterns to avoid bash quoting issues
check_pattern() {
  local target="$1"
  local regex="$2"
  local category="$3"

  # grep -Hn: always show filename + line number
  # -i: case-insensitive, -E: extended regex, -r: recursive
  # --exclude-dir=test: skip test directories (test fixtures commonly use fake credentials)
  # --exclude='*_test.dart': skip Dart test files
  # 2>/dev/null: suppress errors (permission denied etc.)
  # || true: don't fail if no matches
  local matches
  matches=$(grep -rHn -i -E "$regex" "$target" --exclude-dir=test --exclude='*_test.dart' --exclude-dir=.github 2>/dev/null | cut -d: -f1,2 || true)

  if [ -n "$matches" ]; then
    while IFS= read -r line; do
      if [[ "$line" == *:* ]]; then
        filepath="${line%%:*}"
        lineno="${line##*:}"
      else
        filepath="$target"
        lineno="$line"
      fi
      report_match "$filepath" "$lineno" "$category"
    done <<< "$matches"
  fi
}

echo "=== Scanning source files for credentials ==="

# Pattern: credential assignment syntax (key = value with 8+ chars)
# Uses \S (non-whitespace) to catch both quoted and unquoted values
# Requires assignment operator (= or :) to avoid matching ordinary words

check_pattern "." 'api[_-]?key[[:space:]]*[:=][[:space:]]*\S{8,}' "API Key"
check_pattern "." 'secret[_-]?key[[:space:]]*[:=][[:space:]]*\S{8,}' "Secret Key"
check_pattern "." 'auth[_-]?token[[:space:]]*[:=][[:space:]]*\S{8,}' "Auth Token"
check_pattern "." 'access[_-]?token[[:space:]]*[:=][[:space:]]*\S{8,}' "Access Token"
# Note: password pattern omitted to avoid false positives in legitimate auth code

# Pattern: well-known API key formats
check_pattern "." 'sk-[a-zA-Z0-9]{20,}' "OpenAI Key"
check_pattern "." 'ghp_[a-zA-Z0-9]{36}' "GitHub Token"
check_pattern "." 'AKIA[0-9A-Z]{16}' "AWS Access Key"
check_pattern "." 'ya29\.[a-zA-Z0-9_.-]+' "Google OAuth"

echo "=== Source file scan complete ==="

# Check .env files specifically
echo "=== Scanning .env files ==="

if ls .env* 1>/dev/null 2>&1; then
  for envfile in .env .env.local .env.*.local; do
    if [ -f "$envfile" ]; then
      check_pattern "$envfile" 'api[_-]?key[[:space:]]*[:=][[:space:]]*\S{8,}' "API Key (.env)"
      check_pattern "$envfile" 'secret[_-]?key[[:space:]]*[:=][[:space:]]*\S{8,}' "Secret Key (.env)"
      check_pattern "$envfile" 'auth[_-]?token[[:space:]]*[:=][[:space:]]*\S{8,}' "Auth Token (.env)"
      check_pattern "$envfile" 'access[_-]?token[[:space:]]*[:=][[:space:]]*\S{8,}' "Access Token (.env)"
    fi
  done
fi

echo "=== .env scan complete ==="

# Exit with 1 if any secrets were found, 0 if clean
if [ "$FOUND" -eq 1 ]; then
  exit 1
else
  exit 0
fi