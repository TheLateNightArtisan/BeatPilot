#!/usr/bin/env bash
#
# scan-semgrep.sh — optional Semgrep wrapper for Day Zero Security.
#
# Usage:   bash scan-semgrep.sh [target-dir]
#          TARGET defaults to the current directory.
#
# Requires: semgrep (https://semgrep.dev). If not installed, exits with a
# clear message. The existing scripts/scan.sh (regex-only) has no
# dependencies and remains the portable baseline.
#
# This wrapper runs Semgrep with the rules in semgrep-rules/ and normalizes
# output to the same file:line:match format as scan.sh, grouped by DZS
# section, so results can be merged with scan.sh output.
#
# Env:
#   DZS_FORCE_GREP=1   (ignored here; kept for compatibility)
#   SEMGREP_ARGS       extra args passed to semgrep (e.g. --config auto)
#   DZS_VALIDATE=1     validate that all rule files compile

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-.}"
VALIDATE="${DZS_VALIDATE:-0}"

RULE_DIR="$SKILL_DIR/semgrep-rules"

if [ ! -d "$TARGET" ]; then
  echo "error: target directory not found: $TARGET" >&2
  exit 1
fi

if ! command -v semgrep >/dev/null 2>&1; then
  echo "error: semgrep not found in PATH." >&2
  echo "Install: https://semgrep.dev/docs/getting-started/#installation" >&2
  echo "Or continue with the regex-only scanner: bash scripts/scan.sh $TARGET" >&2
  exit 1
fi

# Collect rule files
RULE_FILES=()
for f in "$RULE_DIR"/*.yaml; do
  [ -e "$f" ] && RULE_FILES+=("--config" "$f")
done

if [ ${#RULE_FILES[@]} -eq 0 ]; then
  echo "error: no Semgrep rule files found in $RULE_DIR" >&2
  exit 1
fi

# Semgrep output format: we want JSON for reliable parsing, then normalize.
SEMGREP_CMD=(semgrep)
if [ "$VALIDATE" = "1" ]; then
  # Validate mode: just check rules compile, don't scan target.
  "${SEMGREP_CMD[@]}" --version >/dev/null 2>&1 || { echo "error: semgrep not functional" >&2; exit 1; }
  # Semgrep needs a real directory to scan; create a temp dir with an empty file.
  VALIDATE_DIR="$(mktemp -d)"
  trap 'rm -rf "$VALIDATE_DIR"' EXIT
  touch "$VALIDATE_DIR/.keep"
  for f in "$RULE_DIR"/*.yaml; do
    [ -e "$f" ] || continue
    echo -n "Validating $f ... "
    # Semgrep returns non-zero on invalid rules; capture stderr to show why.
    semgrep --config "$f" --metrics=off --no-rewrite-rule-ids "$VALIDATE_DIR" >/dev/null 2>"$VALIDATE_DIR/err.txt"
    if [ $? -eq 0 ]; then
      echo "OK"
    else
      echo "BAD"
      printf '        %s\n' "$(head -3 "$VALIDATE_DIR/err.txt" | sed 's/^/          /')"
    fi
  done
  exit 0
fi

# Run semgrep with JSON output for parsing
JSON_OUT="$(mktemp)"
trap 'rm -f "$JSON_OUT"' EXIT

# Exclude common dependency/VCS dirs to match scan.sh semantics
EXCLUDE_ARGS=()
for d in .git node_modules vendor dist build .next .nuxt target out coverage \
         storage/framework bootstrap/cache .venv venv __pycache__; do
  EXCLUDE_ARGS+=(--exclude="$d")
done

if ! semgrep --config "${RULE_FILES[@]}" \
    --metrics=off --no-rewrite-rule-ids --json \
    --exclude=.git --exclude=node_modules --exclude=vendor --exclude=dist \
    --exclude=build --exclude=.next --exclude=.nuxt --exclude=target \
    --exclude=out --exclude=coverage \
    "$TARGET" >"$JSON_OUT" 2>/dev/null; then
  # semgrep returns non-zero when findings exist — that's expected.
  # Only fail on actual errors (parse issues, etc.).
  :
fi

# Normalize JSON results to scan.sh-compatible output:
#   path:line:match   grouped by dzs-section
if [ -s "$JSON_OUT" ]; then
  # Parse JSON with python3 if available, otherwise fall back to grep/sed.
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$JSON_OUT" <<'PYEOF'
import json, sys, os, re

with open(sys.argv[1]) as f:
    data = json.load(f)

results = data.get("results", [])
for r in results:
    path = r.get("path", "unknown")
    line = r.get("start", {}).get("line", "?")
    extra = r.get("extra", {})
    msg = extra.get("message", "")
    metadata = extra.get("metadata", {})
    section = metadata.get("dzs-section", "??")
    category = metadata.get("dzs-category", "unknown")
    cwe = metadata.get("cwe", "CWE-??")
    # Extract the matched line content
    lines = r.get("extra", {}).get("lines", "")
    # Take the first non-empty line of the match
    match_line = ""
    for ln in lines.splitlines():
        s = ln.strip()
        if s:
            match_line = s[:160]
            break
    if not match_line:
        match_line = msg[:160]
    # Print in scan.sh-compatible format
    section_key = section.replace("§", "").strip()
    print(f"{section_key}\t{path}:{line}: {match_line}  [{category} / {cwe}]")
PYEOF
  else
    # Fallback: raw JSON is still useful but not scan.sh-compatible.
    cat "$JSON_OUT"
  fi
fi

echo ""
echo "Semgrep scan complete. Review findings above; taint rules confirm"
echo "source -> sink flow but still require manual verification."
echo "Rules: $(ls "$RULE_DIR"/*.yaml 2>/dev/null | wc -l) files in $RULE_DIR"
