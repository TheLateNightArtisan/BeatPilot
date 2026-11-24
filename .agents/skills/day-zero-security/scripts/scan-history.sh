#!/usr/bin/env bash
#
# scan-history.sh — find secrets in a repository's git HISTORY, not just the
# working tree.
#
# Usage:  bash scan-history.sh [repo-dir] [--max-commits N]
#         Defaults to the current directory and no commit limit.
#
# Why this exists separately from scan.sh: `scan.sh` reads the working tree, so a
# secret that was committed and later "removed" is invisible to it. Deleting the
# line does not un-leak it — it is still in every clone and in the remote. This
# walks every reachable revision instead.
#
# Read-only. Redacts values: prints the location and the KEY NAME, never the
# secret itself, so the output is safe to paste into a ticket.
#
# Env:   DZS_FORCE_GREP=1   Use grep even if ripgrep is installed.

set -uo pipefail

REPO="${1:-.}"
MAX_COMMITS=""

if [ "${2:-}" = "--max-commits" ]; then
  MAX_COMMITS="${3:-}"
elif [ "${1:-}" = "--max-commits" ]; then
  REPO="."
  MAX_COMMITS="${2:-}"
fi

if [ ! -d "$REPO/.git" ] && ! git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: not a git repository: $REPO" >&2
  exit 1
fi

cd "$REPO" || exit 1

if [ "${DZS_FORCE_GREP:-0}" = "1" ] || ! command -v rg >/dev/null 2>&1; then
  ENGINE="grep (POSIX)"
  SEARCH_CMD="grep"
else
  ENGINE="ripgrep"
  SEARCH_CMD="rg"
fi

# Key-name pattern only. We deliberately match the NAME of the credential, then
# report the surrounding line with the value redacted. Matching values would put
# live secrets into CI logs, which is the exact failure we are looking for.
KEY_PATTERN='(password|passwd|pwd|secret|api[_-]?key|access[_-]?key|access[_-]?token|api[_-]?token|auth[_-]?token|bearer|private[_-]?key|client[_-]?secret|connection[_-]?string|working[_-]?key)'

# Fixed-shape tokens: the value alone is the finding, so redact it entirely.
VALUE_PATTERNS=(
  'AKIA[0-9A-Z]{16}'
  'sk_(live|test)_[A-Za-z0-9_]{8,}'
  'gh[pousr]_[A-Za-z0-9]{16,}'
  'AIza[0-9A-Za-z_-]{35}'
  'xox[baprs]-[0-9A-Za-z-]+'
  'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}'
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'
)

# Files that are expected to hold placeholder values, or that exist precisely to
# *describe* credential shapes (this repo's own scanner patterns and docs).
ALLOW_PATH='(docs/|references/|adapters/|examples/|scripts/scan|test/|tests/|spec/|\.github/workflows/|CONTRIBUTING\.md|SECURITY\.md|CHANGELOG\.md)'

redact() {
  # Replace the quoted/bare value that follows a credential key with <redacted>.
  sed -E "s/(${KEY_PATTERN}[[:space:]]*[:=][[:space:]]*)[\"'][^\"']{4,}[\"']/\1<redacted>/Ig"
}

# An actual credential ASSIGNMENT, not a mention of the word. Requiring the
# key -> separator -> quoted-value shape is what keeps prose ("a default admin
# password in generated config") out of the report.
ASSIGN_PATTERN="${KEY_PATTERN}[[:space:]]*[:=][[:space:]]*[\"'][^\"']{4,}"

say() { printf '%s\n' "$*"; }

say "Day-zero secret sweep — git history"
say "Repo    : $(pwd)"
say "Engine  : $ENGINE"
say "Method  : every reachable revision; values redacted"
say ""

if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
  say "Repository has no commits yet — nothing in history to scan."
  exit 0
fi

# Scope: every ref we can reach. Include remote-tracking refs so a secret that was
# pushed and then force-pushed away is still found on a ref that survives locally.
REF_ARGS=(--all)
if git rev-parse --verify --quiet main >/dev/null; then
  :
fi

commits_total="$(git rev-list --count "${REF_ARGS[@]}" 2>/dev/null || echo 0)"
say "Commits : $commits_total reachable across all refs"

if [ -n "$MAX_COMMITS" ]; then
  REF_ARGS+=(--max-count="$MAX_COMMITS")
  say "Limit   : scanning the $MAX_COMMITS most recent commits only"
fi
say ""

hits=0

# --- 1. Fixed-shape tokens anywhere in history ------------------------------
# The token shape IS the finding, so the value is never printed. We track the
# file for each hit so the allowlist can exclude documentation and this repo's
# own scanner patterns.
say "=============================================================="
say "## Fixed-shape tokens in history (CWE-798)"
say "=============================================================="
shape_found=0
for pat in "${VALUE_PATTERNS[@]}"; do
  # `-G<pattern>` (regex), NOT `-S<string>` (fixed string). Using -S with a
  # regex searches for the literal text "AKIA[0-9A-Z]{16}" and therefore never
  # matches anything — a silent zero-hit failure.
  # -G finds commits whose diff added/removed a matching line; --name-only gives
  # the path so the allowlist is applied per file rather than per commit.
  out="$(
    git log "${REF_ARGS[@]}" -G"$pat" --name-only --no-color --format='C %h %s' -- . 2>/dev/null \
      | awk '
          /^C /  { sha = $2; subj = substr($0, index($0, $3)); next }
          NF && sha != "" {
            path = $0
            sub(/^\.\//, "", path)
            print sha "\t" subj "\t" path
            sha = ""
          }' \
      | grep -vE $'\t'"$ALLOW_PATH" \
      | sort -u \
      | head -15
  )"
  if [ -n "$out" ]; then
    printf '%s\n' "$out" | while IFS="$(printf '\t')" read -r sha subj path; do
      printf '  %s  %s  [%s]  %s\n' "$sha" "$subj" "$pat" "$path"
    done
    shape_found=$((shape_found + 1))
  fi
done
if [ "$shape_found" -eq 0 ]; then
  say "  (none)"
else
  hits=$((hits + 1))
fi
say ""

# --- 2. Credential-shaped key/value assignments ----------------------------
# Track the current file from the diff's `+++ b/<path>` header so we only report
# hits in files that are actually allowed to hold credentials.
say "=============================================================="
say "## Credential assignments in history (CWE-798)"
say "=============================================================="
# `git log -G` selects the COMMITS whose diff contains a match, then prints their
# entire diff — so every unrelated `+` line in those commits arrives too. The
# `grep -E "$KEY_PATTERN"` below re-filters the lines; without it the report is
# noise.
kv_out="$(
  git log "${REF_ARGS[@]}" -p --no-color -G"$KEY_PATTERN" 2>/dev/null \
    | awk '
        /^\+\+\+ b\// { path = substr($0, 7); next }
        /^\+\+\+/      { path = ""; next }
        /^diff --git/  { path = ""; next }
        /^rename to /  { path = ""; next }
        /^copy to /    { path = ""; next }
        /^\+[^+]/ {
          if (path == "") next
          line = substr($0, 2)
          sub(/[[:space:]]+$/, "", line)
          if (line == "") next
          print path "\t" line
        }' \
    | grep -E "$ASSIGN_PATTERN" \
    | grep -vE "^($ALLOW_PATH)" \
    | sort -u -t"$(printf '\t')" -k1,1 \
    | head -40 \
    | while IFS="$(printf '\t')" read -r path line; do
        printf '%s:  %s\n' "$path" "$(printf '%s' "$line" | redact)"
      done
)"

if [ -n "$kv_out" ]; then
  printf '%s\n' "$kv_out"
  hits=$((hits + 1))
else
  say "  (none)"
fi
say ""

# --- 3. Where the flagged key names still exist in the tree ----------------
say "=============================================================="
say "## Current locations of the flagged key names"
say "=============================================================="
present="$(
  if [ "$SEARCH_CMD" = "rg" ]; then
    rg --hidden --no-ignore --no-heading --line-number --color never -i \
       -e "$KEY_PATTERN" . 2>/dev/null
  else
    grep -RIn -e "$KEY_PATTERN" . 2>/dev/null
  fi \
  | grep -vE '^\./\.git/' \
  | sed -E 's|^\./||' \
  | grep -vE "^($ALLOW_PATH)" \
  | head -30 \
  | while IFS= read -r line; do
      printf '%s\n' "$(printf '%s' "$line" | redact)"
    done
)"
if [ -n "$present" ]; then
  printf '%s\n' "$present"
  say ""
  say "  ^ These keys still resolve to a value in the working tree."
  say "    Removing them from history does NOT make them safe — rotate first."
else
  say "  (none)"
fi
say ""

say "=============================================================="
if [ "$hits" -eq 0 ]; then
  say "No secret-shaped material found in reachable history."
  say "Note: this checks reachability and name/shape only. It cannot prove"
  say "absence, and it does not read deleted branches or force-pushed refs."
  say "Reference: references/detection-patterns.md §3"
  exit 0
fi
say "Secret-shaped material found in history. Triage every hit above."
say ""
say "REMEDIATION ORDER — this order matters:"
say "  1. ROTATE the credential. It is already compromised; history rewriting"
say "     does not un-leak it, and forks/clones/caches keep their copies."
say "  2. Remove it from the current tree and commit that removal."
say "  3. Purge history (git filter-repo, BFG, or git-filter-repo + force push)."
say "     Treat step 1 as the only one that actually reduces risk."
say "  4. Revoke derived credentials too — tokens, keys and sessions minted"
say "     with the exposed secret remain valid until revoked."
say "  5. Add secret scanning to CI so it cannot recur."
say "Reference: references/detection-patterns.md §3"
say "=============================================================="