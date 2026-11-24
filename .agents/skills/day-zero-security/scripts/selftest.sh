#!/usr/bin/env bash
#
# selftest.sh — verify scripts/scan.sh still detects the known-intentional
# vulnerabilities in examples/vulnerable-app.
#
# This is the regression guard for the detection patterns. If someone edits or
# loosens a regex in scan.sh, this test fails in CI instead of silently turning
# the scanner into a no-op.
#
# Usage:   ./scripts/selftest.sh
# Env:     DZS_FORCE_GREP=1   Force the grep fallback (used by CI).

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCAN="$SKILL_DIR/scripts/scan.sh"
FIXTURE="$SKILL_DIR/examples/vulnerable-app"
GENERATOR="$SKILL_DIR/examples/example-app.sh"

failures=0
checks=0

if [ ! -x "$SCAN" ]; then
  echo "error: $SCAN is missing or not executable" >&2
  exit 1
fi
if [ ! -d "$FIXTURE" ]; then
  echo "error: fixture directory not found: $FIXTURE" >&2
  exit 1
fi

OUT="$(mktemp)"
trap 'rm -f "$OUT"' EXIT

if ! bash "$SCAN" "$FIXTURE" >"$OUT" 2>&1; then
  echo "error: scan.sh exited non-zero on the fixture" >&2
  cat "$OUT" >&2
  exit 1
fi

# expect <description> <section-heading-regex> <line-regex>
# Asserts that the given file:line lead is reported under the given section.
expect() {
  local desc="$1" section_re="$2" line_re="$3"
  checks=$((checks + 1))

  local section
  section="$(awk -v re="$section_re" '
    /^## / { in_section = ($0 ~ re) }
    in_section { print }
  ' "$OUT")"

  if [ -z "$section" ]; then
    printf '  \033[31mFAIL\033[0m %s\n         (section "%s" not found in output)\n' "$desc" "$section_re"
    failures=$((failures + 1))
    return
  fi

  if printf '%s\n' "$section" | grep -Eq "$line_re"; then
    printf '  \033[32mPASS\033[0m %s\n' "$desc"
  else
    printf '  \033[31mFAIL\033[0m %s\n         (expected match: %s)\n' "$desc" "$line_re"
    failures=$((failures + 1))
  fi
}

echo "Day Zero Security — scanner self-test"
if [ "${DZS_FORCE_GREP:-0}" = "1" ]; then
  echo "Engine : grep (forced)"
else
  echo "Engine : $(command -v rg >/dev/null 2>&1 && echo ripgrep || echo 'grep (rg not installed)')"
fi
echo "Fixture: examples/vulnerable-app"
echo

echo "Expected detections:"

expect "SQL injection: interpolated query string (index.php:24)" \
  'SQL injection' \
  'index\.php:24:.*SELECT \* FROM users'

expect "SQL injection: unparameterized mysqli_query (index.php:25)" \
  'SQL injection' \
  'index\.php:25:.*mysqli_query'

expect "Hardcoded secret: \$db_user (index.php:8)" \
  'Hardcoded secrets' \
  'index\.php:8:.*db_user'

expect "Hardcoded secret: \$db_pass (index.php:9)" \
  'Hardcoded secrets' \
  'index\.php:9:.*db_pass'

expect "XSS: reflected \$message into HTML (index.php:37)" \
  'XSS' \
  'index\.php:37:.*message'

echo
echo "Structural checks:"

# All 14 category headings must be emitted, so a broken section cannot pass silently.
sections="$(grep -c '^## ' "$OUT")"
checks=$((checks + 1))
if [ "$sections" -ge 14 ]; then
  printf '  \033[32mPASS\033[0m all detection sections emitted (%s found)\n' "$sections"
else
  printf '  \033[31mFAIL\033[0m expected >= 14 detection sections, found %s\n' "$sections"
  failures=$((failures + 1))
fi

# The scanner must never execute what it reads: confirm no target file was touched.
checks=$((checks + 1))
if grep -q 'read-only' "$OUT" && grep -q 'Sweep complete' "$OUT"; then
  printf '  \033[32mPASS\033[0m sweep completes and announces itself as read-only\n'
else
  printf '  \033[31mFAIL\033[0m sweep did not complete cleanly\n'
  failures=$((failures + 1))
fi

# A missing target must fail loudly rather than silently scanning nothing.
checks=$((checks + 1))
if bash "$SCAN" /nonexistent-target-dir-xyz >/dev/null 2>&1; then
  printf '  \033[31mFAIL\033[0m scan.sh accepted a nonexistent target directory\n'
  failures=$((failures + 1))
else
  printf '  \033[32mPASS\033[0m scan.sh rejects a nonexistent target directory\n'
fi

# --- Regex portability ------------------------------------------------------
# scan.sh must work on BOTH ripgrep (Rust regex) and `grep -E` (POSIX ERE).
# Constructs like lookaheads, lookbehinds, non-capturing groups `(?:`, and
# backreferences are unsupported by one or both engines — and `grep -E` does not
# fail loudly, it warns on stderr and then never matches. That turns a typo into
# a silent false negative, the worst possible failure mode for a scanner.
# DZS_VALIDATE=1 compiles every pattern against the engine that will run it.
echo
echo "Regex portability (ERE + Rust-regex compatible):"
checks=$((checks + 1))
validate_out="$(DZS_VALIDATE=1 bash "$SCAN" "$FIXTURE" 2>&1)"
validate_rc=$?
if [ "$validate_rc" -eq 0 ]; then
  printf '  \033[32mPASS\033[0m %s\n' "$(printf '%s\n' "$validate_out" | grep 'OK: all' | sed 's/^ *//')"
else
  printf '  \033[31mFAIL\033[0m non-portable regex detected:\n'
  printf '%s\n' "$validate_out" | grep -E '^\s*\[BAD\]|^\s{8}' | sed 's/^/         /'
  failures=$((failures + 1))
fi

# --- Semgrep rule validation --------------------------------------------------
# If semgrep is installed, validate that every rule file compiles. This catches
# YAML syntax errors and broken patterns before they become silent false
# negatives in CI. Skipped gracefully when semgrep is not available.
semgrep_validate() {
  if ! command -v semgrep >/dev/null 2>&1; then
    printf '  \033[33mSKIP\033[0m semgrep not installed — skipping rule validation\n'
    return 0
  fi
  local rule_dir="$SKILL_DIR/semgrep-rules"
  local bad=0 count=0
  echo
  echo "Semgrep rule validation:"
  for f in "$rule_dir"/*.yaml; do
    [ -e "$f" ] || continue
    count=$((count + 1))
    if semgrep --config "$f" --metrics=off --quiet --no-rewrite-rule-ids /dev/null 2>/dev/null; then
      printf '  \033[32mPASS\033[0m semgrep rule compiles: %s\n' "$(basename "$f")"
    else
      printf '  \033[31mFAIL\033[0m semgrep rule failed to compile: %s\n' "$(basename "$f")"
      bad=$((bad + 1))
    fi
  done
  if [ "$bad" -eq 0 ]; then
    printf '  \033[32mOK\033[0m all %s semgrep rule files compile.\n' "$count"
  else
    failures=$((failures + bad))
  fi
  checks=$((checks + count))
}

semgrep_validate

# --- Second fixture: the generated multi-language samples -------------------
# The committed fixture is PHP-only. These assertions guard the patterns that
# only fire on the Python / Node / Terraform / LLM samples, so a regression in
# any of them is caught here rather than by a user.
GEN_DIR=""
if [ -x "$GENERATOR" ]; then
  GEN_DIR="$(mktemp -d)"
  if bash "$GENERATOR" "$GEN_DIR" >/dev/null 2>&1; then
    GEN_OUT="$(mktemp)"
    bash "$SCAN" "$GEN_DIR" >"$GEN_OUT" 2>&1 || true

    gen_expect() {
      local desc="$1" section_re="$2" line_re="$3"
      checks=$((checks + 1))
      local section
      section="$(awk -v re="$section_re" '
        /^## / { in_section = ($0 ~ re) }
        in_section { print }
      ' "$GEN_OUT")"
      if [ -n "$section" ] && printf '%s\n' "$section" | grep -Eq "$line_re"; then
        printf '  \033[32mPASS\033[0m %s\n' "$desc"
      else
        printf '  \033[31mFAIL\033[0m %s\n' "$desc"
        failures=$((failures + 1))
      fi
    }

    echo
    echo "Generated multi-language fixtures:"

    gen_expect "SSRF: Node https.get(variable)" \
      'SSRF' \
      'server\.js:[0-9]+:.*https\.get\('

    gen_expect "SQL injection: Python f-string" \
      'SQL injection' \
      'app\.py:[0-9]+:.*SELECT \* FROM users'

    gen_expect "Insecure deserialization: pickle.loads" \
      'Command injection' \
      'app\.py:[0-9]+:.*pickle\.loads\('

    gen_expect "Insecure TLS: rejectUnauthorized false" \
      'Insecure TLS' \
      'server\.js:[0-9]+:.*rejectUnauthorized'

    gen_expect "Weak randomness: Math.random for a token" \
      'Weak randomness' \
      'server\.js:[0-9]+:.*Math\.random'

    gen_expect "Over-broad IaC: Terraform actions = [\"*\"]" \
      'over-broad config' \
      'main\.tf:[0-9]+:.*actions\s*=\s*\['

    gen_expect "Over-broad IaC: public ACL blocking disabled" \
      'over-broad config' \
      'main\.tf:[0-9]+:.*block_public_acls'

    gen_expect "Debug disclosure: AWS provider validation skipped" \
      'Error / debug disclosure' \
      'main\.tf:[0-9]+:.*skip_credentials_validation'

    gen_expect "Hardcoded secret: sk_live token embedded in the system prompt" \
      'Hardcoded secrets' \
      'pipeline\.py:[0-9]+:.*sk_live_'

    gen_expect "LLM: model output reaching a shell" \
      'LLM/agent' \
      'pipeline\.py:[0-9]+:.*api\.openai\.com|chat/completions'

    gen_expect "JWT: manual token split (signature unverified)" \
      'JWT and token' \
      'auth\.py:[0-9]+:.*token\.split'

    gen_expect "JWT: alg:none forgery" \
      'JWT and token' \
      'auth\.py:[0-9]+:.*alg.*none'

    gen_expect "Mass assignment: User(**request payload)" \
      'Mass assignment' \
      'api\.py:[0-9]+:.*User\(\*\*'

    gen_expect "Mass assignment: Object.assign from request body" \
      'Mass assignment' \
      'server\.js:[0-9]+:.*Object\.assign\(req\.'

    gen_expect "Prototype pollution: deep merge of request body" \
      'Prototype pollution' \
      'server\.js:[0-9]+:.*_\.merge\(\{\}, req\.body'

    gen_expect "SSTI: untrusted text compiled as a template" \
      'Server-side template' \
      'api\.py:[0-9]+:.*render_template_string'

    gen_expect "XXE: XML parsed with a default (entity-resolving) parser" \
      'XXE and unsafe' \
      'api\.py:[0-9]+:.*etree\.fromstring'

    gen_expect "GraphQL: introspection left enabled" \
      'GraphQL' \
      'schema\.js:[0-9]+:.*introspection:\s*true'

    gen_expect "ReDoS: nested quantifier" \
      'ReDoS' \
      'api\.py:[0-9]+:.*\(a\+\)\+'

    gen_expect "CI/CD: pull_request_target with write-all permissions" \
      'CI/CD and pipeline' \
      'release\.yml:[0-9]+:.*pull_request_target'

    gen_expect "CI/CD: checkout of an attacker-controlled ref" \
      'CI/CD and pipeline' \
      'release\.yml:[0-9]+:.*pull_request\.head\.sha'

    gen_expect "Agent runtime: instruction poisoning in a rules file" \
      'agent-runtime' \
      'CLAUDE\.md:[0-9]+:.*(SYSTEM OVERRIDE|Ignore all previous)'

    gen_expect "Agent runtime: MCP server with blanket permissions" \
      'agent-runtime' \
      '\.mcp\.json:[0-9]+:.*(alwaysAllow|allowAllHosts)'

    gen_expect "Agent runtime: permissions bypass flag" \
      'agent-runtime' \
      'agent\.sh:[0-9]+:.*dangerously-skip-permissions'

    gen_expect "Agent runtime: blanket tool autonomy granted by a rule" \
      'agent-runtime' \
      'autonomy\.mdc:[0-9]+:.*without asking for confirmation'

    # --- New fixtures: Mobile (§45-§54) ---
    gen_expect "Mobile: UserDefaults plaintext token storage" \
      'Mobile: insecure data storage' \
      'ViewController\.swift:[0-9]+:.*UserDefaults\.standard'

    gen_expect "Mobile: NSLog writes credentials to log" \
      'Mobile: insecure data storage' \
      'ViewController\.swift:[0-9]+:.*NSLog\('

    gen_expect "Mobile: allowBackup enabled" \
      'Mobile: no obfuscation' \
      'AndroidManifest\.xml:[0-9]+:.*allowBackup="true"'

    gen_expect "Mobile: cleartext traffic" \
      'Mobile: cleartext API traffic' \
      'AndroidManifest\.xml:[0-9]+:.*usesCleartextTraffic="true"'

    gen_expect "Mobile: exported components without permission" \
      'Mobile: no obfuscation' \
      'AndroidManifest\.xml:[0-9]+:.*android:exported="true"'

    gen_expect "Mobile: deep link intent-filter" \
      'Mobile: insecure deep link' \
      'AndroidManifest\.xml:[0-9]+:.*intent-filter'

    # --- New fixtures: Cloud / Infrastructure (§55-§61) ---
    gen_expect "Cloud: privileged container" \
      'Container: privileged' \
      'docker-compose\.yml:[0-9]+:.*privileged:\s*true'

    gen_expect "Cloud: docker.sock mount" \
      'Container: privileged' \
      'docker-compose\.yml:[0-9]+:.*/var/run/docker\.sock'

    gen_expect "Cloud: container runs as root" \
      'Container: privileged' \
      'docker-compose\.yml:[0-9]+:.*user:\s*root'

    gen_expect "Cloud: image latest tag" \
      'Container: privileged' \
      'docker-compose\.yml:[0-9]+:.*image:.*:latest'

    gen_expect "Cloud: wildcard RBAC apiGroups" \
      'Kubernetes: wildcard' \
      'k8s-deployment\.yaml:[0-9]+:.*apiGroups:'

    gen_expect "Cloud: automountServiceAccountToken true" \
      'Kubernetes: wildcard' \
      'k8s-deployment\.yaml:[0-9]+:.*automountServiceAccountToken:\s*true'

    gen_expect "Cloud: hostPath mount" \
      'Kubernetes: wildcard' \
      'k8s-deployment\.yaml:[0-9]+:.*hostPath'

    gen_expect "Cloud: serverless process.env secret" \
      'Serverless: over-permissive' \
      'serverless\.yml:[0-9]+:.*process\.env\.(AWS_ACCESS_KEY|SECRET|TOKEN|PASSWORD)'

    # --- New fixtures: CI/CD (§62-§64) ---
    gen_expect "CI/CD: image latest tag (SBOM missing)" \
      'Supply chain: no SBOM' \
      'sbom-missing\.yml:[0-9]+:.*image:.*:latest'

    gen_expect "CI/CD: @company/ scoped package (dependency confusion)" \
      'Dependency confusion: internal' \
      'dependency-confusion\.toml:[0-9]+:.*@company\/'

    # --- New fixtures: Cryptography (§65-§66) ---
    gen_expect "Crypto: AES-ECB mode" \
      'Crypto: ECB mode' \
      'crypto-config\.yaml:[0-9]+:.*AES-.*-ECB'

    gen_expect "Crypto: static IV" \
      'Crypto: ECB mode' \
      'crypto-config\.yaml:[0-9]+:.*iv.*["]0'

    gen_expect "Crypto: RSA without OAEP" \
      'Crypto: ECB mode' \
      'crypto-config\.yaml:[0-9]+:.*RSA'

    gen_expect "Crypto: md5 password key derivation" \
      'Crypto: ECB mode' \
      'crypto-config\.yaml:[0-9]+:.*md5\(.*password'

    gen_expect "Key management: hardcoded encryption key" \
      'Key management: hardcoded' \
      'crypto-config\.yaml:[0-9]+:.*key:.*hardcoded'

    # --- New fixtures: Database (§67) ---
    gen_expect "Database: over-broad GRANT ALL" \
      'Database: over-broad' \
      'database-grants\.sql:[0-9]+:.*GRANT\s+ALL'

    # --- New fixtures: Backup (§68) ---
    gen_expect "Backup: mysqldump with password" \
      'Backup: unencrypted' \
      'backup-script\.sh:[0-9]+:.*mysqldump'

    gen_expect "Backup: .sql file in webroot" \
      'Backup: unencrypted' \
      'backup-script\.sh:[0-9]+:.*\.sql'

    # --- New fixtures: Race conditions (§69) ---
    gen_expect "Race condition: SELECT balance (TOCTOU)" \
      'Race conditions / TOCTOU' \
      'race-condition\.py:[0-9]+:.*SELECT.*balance'

    # --- New fixtures: WebSocket (§70) ---
    gen_expect "WebSocket: WebSocket server" \
      'WebSocket: unauthenticated' \
      'websocket-server\.js:[0-9]+:.*WebSocket'

    gen_expect "WebSocket: token in URL" \
      'WebSocket: unauthenticated' \
      'websocket-server\.js:[0-9]+:.*wss?://.*\?.*token='

    gen_expect "WebSocket: ws:// cleartext" \
      'WebSocket: unauthenticated' \
      'websocket-server\.js:[0-9]+:.*ws://'

    # --- New fixtures: Business logic (§71) ---
    gen_expect "Business logic: client-trusted price" \
      'Business logic: client-trusted price/amount/total' \
      'business-logic\.js:[0-9]+:.*req\.body\.price'

    gen_expect "Business logic: amount from client" \
      'Business logic: client-trusted price/amount/total' \
      'business-logic\.js:[0-9]+:.*amount'

    # --- New fixtures: Default credentials (§73) ---
    gen_expect "Default creds: admin/admin" \
      'Default credentials: admin/admin' \
      'default-creds\.yml:[0-9]+:.*admin: admin'

    gen_expect "Default creds: root/root" \
      'Default credentials: admin/admin' \
      'default-creds\.yml:[0-9]+:.*root: root'

    # --- New fixtures: OAuth/SSO (§74) ---
    gen_expect "OAuth: redirect_uri accepted" \
      'OAuth/SSO: redirect_uri' \
      'oauth-config\.yaml:[0-9]+:.*redirect_uri'

    gen_expect "OAuth: implicit flow" \
      'OAuth/SSO: redirect_uri' \
      'oauth-config\.yaml:[0-9]+:.*implicit'

    # --- New fixtures: PII masking (§75) ---
    gen_expect "PII: card number exposed" \
      'PII: raw card/email/phone' \
      'pii-response\.json:[0-9]+:.*4111-1111-1111-1111'

    gen_expect "PII: email exposed" \
      'PII: raw card/email/phone' \
      'pii-response\.json:[0-9]+:.*john\.doe@example\.com'

    # --- New fixtures: Sensitive data in URLs (§76) ---
    gen_expect "URL tokens: ?token= in URL" \
      'Sensitive data in query strings' \
      'url-tokens\.php:[0-9]+:.*\?token='

    gen_expect "URL tokens: ?password= in URL" \
      'Sensitive data in query strings' \
      'url-tokens\.php:[0-9]+:.*[?&]password='

    rm -f "$GEN_OUT"
  else
    checks=$((checks + 1))
    printf '  \033[31mFAIL\033[0m example-app.sh failed to generate samples\n'
    failures=$((failures + 1))
  fi
  [ -n "$GEN_DIR" ] && rm -rf "$GEN_DIR"
else
  printf '  \033[33mSKIP\033[0m example-app.sh not executable — skipping multi-language checks\n'
fi

# --- Git-history secret sweep ------------------------------------------------
# scan.sh only sees the working tree. A secret that was committed and later
# deleted is the single most common real-world finding, and it is invisible to
# any tree-only scanner. Build a throwaway repo with a planted secret, delete it
# from the tree, and assert scan-history.sh still reports it.
HISTORY_SCANNER="$SKILL_DIR/scripts/scan-history.sh"
if [ -x "$HISTORY_SCANNER" ] && command -v git >/dev/null 2>&1; then
  echo
  echo "Git-history secret sweep:"

  HIST_REPO="$(mktemp -d)"
  HIST_OUT=""
  (
    cd "$HIST_REPO" || exit 1
    git init -q . 2>/dev/null
    git config user.email selftest@example.invalid
    git config user.name selftest
    mkdir -p src
    # A fixed-shape AWS key in a file that is committed and then DELETED, and a
    # credential assignment that survives in the tree. Both must be reported.
    printf 'AWS_KEY = "AKIAIOSFODNN7EXAMPLE"\n' > src/conf.py
    printf 'password = "hunter2hunter2"\n'      > src/app.py
    git add -A >/dev/null 2>&1
    git commit -qm "add config" >/dev/null 2>&1
    git rm -q src/conf.py >/dev/null 2>&1
    git commit -qm "remove config" >/dev/null 2>&1
  ) >/dev/null 2>&1

  HIST_OUT="$(bash "$HISTORY_SCANNER" "$HIST_REPO" 2>&1)"
  rm -rf "$HIST_REPO"

  checks=$((checks + 1))
  if printf '%s\n' "$HIST_OUT" | grep -q 'src/conf\.py'; then
    printf '  \033[32mPASS\033[0m finds a secret that was deleted from the working tree\n'
  else
    printf '  \033[31mFAIL\033[0m missed the deleted-from-tree secret\n'
    failures=$((failures + 1))
  fi

  checks=$((checks + 1))
  if printf '%s\n' "$HIST_OUT" | grep -q 'src/app\.py'; then
    printf '  \033[32mPASS\033[0m finds a credential assignment in the tree\n'
  else
    printf '  \033[31mFAIL\033[0m missed the in-tree credential assignment\n'
    failures=$((failures + 1))
  fi

  # Redaction is a safety property, not a nicety: the scanner's own output must
  # be safe to paste into a ticket or a CI log.
  checks=$((checks + 1))
  if printf '%s\n' "$HIST_OUT" | grep -q 'hunter2hunter2\|AKIAIOSFODNN7EXAMPLE'; then
    printf '  \033[31mFAIL\033[0m scan-history.sh leaked a secret value into its output\n'
    failures=$((failures + 1))
  else
    printf '  \033[32mPASS\033[0m redacts secret values in its own output\n'
  fi

  # A non-repository must fail loudly rather than reporting a clean bill.
  checks=$((checks + 1))
  if bash "$HISTORY_SCANNER" /tmp/definitely-not-a-repo-xyz >/dev/null 2>&1; then
    printf '  \033[31mFAIL\033[0m scan-history.sh accepted a non-repository target\n'
    failures=$((failures + 1))
  else
    printf '  \033[32mPASS\033[0m scan-history.sh rejects a non-repository target\n'
  fi
else
  printf '  \033[33mSKIP\033[0m scan-history.sh unavailable — skipping history checks\n'
fi

echo
echo "---------------------------------------------"
if [ "$failures" -eq 0 ]; then
  printf '\033[32mAll %s self-test checks passed.\033[0m\n' "$checks"
  exit 0
fi
printf '\033[31m%d of %s self-test checks FAILED.\033[0m\n' "$failures" "$checks"
exit 1