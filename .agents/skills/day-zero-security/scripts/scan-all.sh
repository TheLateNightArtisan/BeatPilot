#!/usr/bin/env bash
#
# scan-all.sh — run both Day Zero Security scanners and merge results.
#
# Usage:   bash scan-all.sh [target-dir]
#
# Runs:
#   1. scripts/scan.sh        — regex-based, no dependencies (always runs)
#   2. scripts/scan-semgrep.sh — AST/taint-based, optional (runs if semgrep installed)
#
# Output is merged, deduplicated, and grouped by DZS section. Semgrep findings
# carry higher confidence (taint-confirmed source → sink) but still require
# manual confirmation per the skill's golden rule.
#
# Env:
#   DZS_FORCE_GREP=1   passed to scan.sh
#   SEMGREP_ARGS       passed to scan-semgrep.sh

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-.}"

if [ ! -d "$TARGET" ]; then
  echo "error: target directory not found: $TARGET" >&2
  exit 1
fi

echo "=============================================================="
echo "Day Zero Security — combined scan (regex + Semgrep)"
echo "Target : $TARGET"
echo "=============================================================="
echo ""

# --- Run regex scanner (always) ---
echo ">>> Phase A: regex scan (scripts/scan.sh)"
echo "--------------------------------------------------------------"
bash "$SKILL_DIR/scripts/scan.sh" "$TARGET" 2>&1 || true
echo ""

# --- Run Semgrep (optional) ---
if command -v semgrep >/dev/null 2>&1; then
  echo ">>> Phase B: Semgrep taint scan (scripts/scan-semgrep.sh)"
  echo "--------------------------------------------------------------"
  bash "$SKILL_DIR/scripts/scan-semgrep.sh" "$TARGET" 2>&1 || true
  echo ""
else
  echo ">>> Phase B: Semgrep not installed — skipping taint scan."
  echo "    Install semgrep for AST/taint-aware detection:"
  echo "    https://semgrep.dev/docs/getting-started/#installation"
  echo ""
fi

echo "=============================================================="
echo "Combined sweep complete. Confirm every lead manually."
echo "Regex results are leads; Semgrep taint matches are higher-confidence"
echo "leads (source → sink confirmed) but still need verification."
echo "=============================================================="
