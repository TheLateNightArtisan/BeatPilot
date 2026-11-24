#!/usr/bin/env bash
#
# scan.sh — day-zero security detection sweep (read-only).
#
# Usage:   bash scan.sh [target-dir]
#          TARGET defaults to the current directory.
#
# Prints file:line leads grouped by vulnerability category. Uses ripgrep (rg)
# if available, otherwise falls back to grep -R. This tool ONLY reads files;
# it never modifies anything and never executes discovered code.
#
# IMPORTANT: output is LEADS, not findings. Every hit must be manually confirmed
# by reading the code and tracing source -> sink (see references/detection-patterns.md).
#
# Env:
#   DZS_FORCE_GREP=1   Ignore ripgrep even when installed (exercises the fallback).
#   DZS_VALIDATE=1     Compile every pattern against the active engine and report
#                      regex syntax it cannot honour, then exit. scripts/selftest.sh
#                      runs this, because an unsupported construct fails silently:
#                      `grep -E` warns on stderr and then simply never matches,
#                      which turns a detection into a permanent false negative.

set -uo pipefail

TARGET="${1:-.}"
FORCE_GREP="${DZS_FORCE_GREP:-0}"
VALIDATE="${DZS_VALIDATE:-0}"

# Every pattern handed to section(), collected so DZS_VALIDATE can compile them.
ALL_PATTERNS=()

if [ ! -d "$TARGET" ]; then
  echo "error: target directory not found: $TARGET" >&2
  exit 1
fi

# Directories we never want to scan (deps, vcs, build output).
EXCLUDES=(.git node_modules vendor dist build .next .nuxt target out coverage \
          storage/framework bootstrap/cache .venv venv __pycache__)

have_rg() { [ "$FORCE_GREP" != "1" ] && command -v rg >/dev/null 2>&1; }

# search <pattern> : print "path:line:match" for a case-insensitive regex.
# Both engines are configured to produce equivalent results: ripgrep by default
# skips hidden files and honours .gitignore, which would hide exactly the files
# most worth scanning (.env, dotfile config, CI definitions). Hence --hidden and
# --no-ignore, so rg matches the semantics of `grep -R`.
search() {
  local pattern="$1"
  if have_rg; then
    local rg_excludes=()
    for d in "${EXCLUDES[@]}"; do rg_excludes+=(--glob "!${d}/**"); done
    rg --no-heading --line-number --color never --hidden --no-ignore \
       "${rg_excludes[@]}" -i -e "$pattern" "$TARGET" 2>/dev/null
  else
    local grep_excludes=()
    for d in "${EXCLUDES[@]}"; do grep_excludes+=(--exclude-dir="$d"); done
    grep -RInE "${grep_excludes[@]}" -e "$pattern" "$TARGET" 2>/dev/null
  fi
}

# section <title> <pattern...> : run one or more patterns under a heading and
# print a hit count.
section() {
  local title="$1"; shift
  local out="" tmp p
  for p in "$@"; do
    ALL_PATTERNS+=("$p")
    if [ "$VALIDATE" = "1" ]; then continue; fi
    tmp="$(search "$p")"
    [ -n "$tmp" ] && out+="$tmp"$'\n'
  done
  [ "$VALIDATE" = "1" ] && return 0
  # Drop blank lines and de-duplicate identical file:line:match rows that were
  # matched by more than one pattern in the same section.
  out="$(printf '%s' "$out" | sed '/^$/d' | sort -u)"
  local count
  count="$(printf '%s' "$out" | grep -c . || true)"
  echo ""
  echo "=============================================================="
  echo "## ${title}  (${count} hit(s))"
  echo "=============================================================="
  if [ -n "$out" ]; then
    printf '%s\n' "$out"
  else
    echo "  (none)"
  fi
}

# Compile every collected pattern against the engine that will actually run it.
# Both engines are strict about different things, so this checks the one in use.
# Exit status: 0 = every pattern compiles; 1 = at least one is not portable.
validate_patterns() {
  local p err rc bad=0 count=0
  echo "Pattern validation"
  if have_rg; then echo "  engine: ripgrep"; else echo "  engine: grep (POSIX ERE)"; fi
  echo "  patterns: ${#ALL_PATTERNS[@]}"
  echo ""

  for p in "${ALL_PATTERNS[@]}"; do
    count=$((count + 1))
    if have_rg; then
      err="$(rg --hidden --no-ignore --color never -i -e "$p" "$TARGET" 2>&1 >/dev/null)"
      rc=$?
    else
      err="$(grep -RInE -e "$p" "$TARGET" 2>&1 >/dev/null)"
      rc=$?
    fi
    # grep/rg exit 0 = matched, 1 = no match (fine), >=2 = the regex failed to compile.
    if [ "$rc" -ge 2 ] || [ -n "$err" ]; then
      bad=$((bad + 1))
      printf '  [BAD] %s\n' "$p"
      [ -n "$err" ] && printf '        %s\n' "$err"
    fi
  done

  echo ""
  if [ "$bad" -eq 0 ]; then
    echo "  OK: all $count patterns compile on this engine."
    return 0
  fi
  echo "  FAIL: $bad of $count patterns are not portable."
  echo ""
  echo "  These constructs are NOT supported by grep -E and/or ripgrep's default"
  echo "  engine, and fail silently (no match, no error): lookaheads, lookbehinds,"
  echo "  non-capturing groups '(?:', named groups '(?<', inline flags '(?i',"
  echo "  and backreferences. Rewrite them in portable ERE."
  return 1
}

echo "Day-zero security sweep"
echo "Target : $TARGET"
if have_rg; then echo "Engine : ripgrep"; else echo "Engine : grep (POSIX)"; fi
echo "Note   : read-only. Hits are LEADS; confirm each manually (source -> sink)."

# --- 1. SQL injection (interpolated/concatenated queries) -------------------
section "SQL injection: interpolated/concatenated queries (CWE-89)" \
  '->query\(.*\$' \
  'mysqli_query\(.*\$' \
  '(execute|query)\(\s*[fF]?["'"'"'].*(\{|\$|%s|%d|\+)' \
  '(SELECT|INSERT|UPDATE|DELETE).*["'"'"']\s*\.\s*\$' \
  '"(SELECT|INSERT INTO|UPDATE|DELETE FROM)[^"]*\$[A-Za-z_]' \
  "'(SELECT|INSERT INTO|UPDATE|DELETE FROM)[^']*\\\$[A-Za-z_]" \
  '\.format\(.*(SELECT|INSERT|UPDATE|DELETE)' \
  '(SELECT|INSERT|UPDATE|DELETE)[^;]*(\+\s*\$|\{\{|\{\w+\})'

# --- 2. Hardcoded secrets ----------------------------------------------------
# Two complementary shapes are needed. A key/value literal where the key NAMES a
# credential (works for YAML/JSON/config), and a variable assignment where the
# VARIABLE is named like a credential (works for `$db_pass = '...'` in PHP/shell).
# Either alone leaves gaps: the variable form misses `api_token: "..."` in YAML,
# the key-name form misses `$db_pass` in PHP. Keep both.
section "Hardcoded secrets / credentials (CWE-798)" \
  '(password|passwd|pwd|secret|api[_-]?key|access[_-]?key|working[_-]?key|private[_-]?key|bearer|auth[_-]?token|api[_-]?token|access[_-]?token|session[_-]?secret|client[_-]?secret)\s*[=:]\s*["'"'"'][^"'"'"']{6,}' \
  '\$(db|database)?_?(pass|passwd|password|secret|token|key|user|api|auth)\w*\s*=\s*["'"'"'][^"'"'"']{4,}' \
  '["'"'"'][a-z_]*(password|passwd|secret|token|apikey|api_key|access_key|bearer|credential)[a-z_]*["'"'"']\s*[:=]>\s*["'"'"'][^"'"'"']{8,}' \
  'define\(\s*["'"'"'](DB_PASS|DB_USER|DB_HOST|DB_NAME)["'"'"']' \
  'getenv\([^)]*\)\s*\?:\s*["'"'"']' \
  'AKIA[0-9A-Z]{16}' \
  'sk_(live|test)_[A-Za-z0-9_]{8,}' \
  'gh[pousr]_[A-Za-z0-9]{16,}' \
  'AIza[0-9A-Za-z_\-]{35}' \
  'xox[baprs]-[0-9A-Za-z-]+' \
  'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}' \
  '-----BEGIN [A-Z ]*PRIVATE KEY-----' \
  'https?://[^/\s:@]+:[^/\s:@]{3,}@' \
  '_auth(Token)?\s*=\s*' \
  'https?://[a-z0-9.-]*npmjs\.org|https?://[a-z0-9.-]*pypi\.org' \
  'X-Amz-Security-Token|aws_secret_access_key\s*=\s*[A-Za-z0-9/+=]{20,}' \
  '^machine ' \
  'login\s+(host\s*\||.*\|).*password'

# --- 3. Authentication weaknesses -------------------------------------------
section "Auth bypass / weak comparison (CWE-287/697)" \
  '(==|===|strcmp)\s*.*(password|passwd|token|otp|secret)' \
  'otp\s*=\s*["'"'"']?[0-9]{4,8}' \
  '(num_rows|rowCount)\s*[=><!]+\s*1'

# --- 4. XSS / unescaped output ----------------------------------------------
section "XSS: unescaped output (CWE-79)" \
  '\{!!.*!!\}' \
  'dangerouslySetInnerHTML' \
  '\bv-html\b' \
  '\|\s*safe\b' \
  'mark_safe\(' \
  '\.innerHTML\s*=' \
  'document\.write\(' \
  'echo\s+\$_(GET|POST|REQUEST)' \
  'print\s+\$_(GET|POST|REQUEST)' \
  '(echo|print)\s*\(?\s*["'"'"'][^\n]{0,80}?<\w+[^\n]{0,80}?\$[A-Za-z_]' \
  'PHP_SELF'

# --- 5. SSRF / outbound from input (CWE-918) --------------------------------
# The metadata-service patterns matter more than they look: on any cloud host an
# SSRF that can reach 169.254.169.254 is immediate cloud-credential theft and
# account takeover, not "High". Escalate severity when one of these hits.
# See detection-patterns §5.
section "SSRF / outbound request from input + metadata-service reachability (CWE-918)" \
  'CURLOPT_FOLLOWLOCATION\s*=>\s*(1|true|TRUE)' \
  'file_get_contents\(\s*\$' \
  '(curl_setopt|CURLOPT_URL).*\$' \
  '(https?)\.(get|request)\(\s*[a-zA-Z_$][\w.]*' \
  'requests\.(get|post|request)\(\s*[a-zA-Z_$][\w.]*' \
  'fetch\(\s*(`)?\$\{' \
  '(url|URL|Url|uri|Uri|endpoint)\s*[:=]\s*(req|request)\.(query|body|params)' \
  'dynamicurl|method_type' \
  '169\.254\.169\.254|metadata\.google\.internal|metadata\.goog' \
  '/latest/meta-data|openid-configuration|computeMetadata/v1'

# --- 6. Insecure TLS ---------------------------------------------------------
section "Insecure TLS / cert verification disabled (CWE-295)" \
  'CURLOPT_SSL_VERIFYPEER\s*(=>|,)\s*(false|0|FALSE)' \
  'CURLOPT_SSL_VERIFYHOST\s*(=>|,)\s*(0|false|FALSE)' \
  'verify\s*=\s*False' \
  'rejectUnauthorized\s*:\s*false' \
  'NODE_TLS_REJECT_UNAUTHORIZED'

# --- 7. Weak randomness ------------------------------------------------------
section "Weak randomness for security use (CWE-330/338)" \
  '\bmt_rand\s*\(' \
  '\brand\s*\(' \
  '\buniqid\s*\(' \
  'Math\.random\s*\(' \
  'random\.(randint|random|choice)\('

# --- 8. Weak crypto / hashing ------------------------------------------------
section "Weak crypto / password hashing (CWE-327/759/916)" \
  '\bmd5\s*\(' \
  '\bsha1\s*\(' \
  'AES-[0-9]+-ECB' \
  'DES-|RC4' \
  'pack\(\s*["'"'"']C\*'

# --- 9. CORS misconfiguration ------------------------------------------------
section "Permissive CORS (CWE-942)" \
  'Access-Control-Allow-Origin["'"'"']?\s*[:,].*\*' \
  "allowed_origins.*\\*" \
  "allowedOrigins.*\\*" \
  "origin\s*:\s*['\"]?\\*" \
  '(cors|Access-Control-Allow-Credentials)[^\n]{0,40}(origin|credentials)\s*:\s*(true|["'"'"']\*["'"'"'])' \
  '\borigin\s*:\s*true\b'

# --- 10. Command injection / dynamic code -----------------------------------
section "Command injection / dynamic code exec (CWE-78/94/502)" \
  '\b(system|exec|shell_exec|passthru|popen|proc_open)\s*\(' \
  'child_process|execSync|spawnSync' \
  'subprocess.*shell\s*=\s*True' \
  '\beval\s*\(' \
  '\bunserialize\s*\(' \
  'pickle\.loads|yaml\.load\s*\(' \
  '(include|require)(_once)?\s*\(?\s*\$_(GET|POST|REQUEST)'

# --- 11. Error / debug disclosure -------------------------------------------
section "Error / debug disclosure (CWE-209/489)" \
  'display_errors["'"'"']?\s*,\s*(1|true|TRUE|["'"'"']On)' \
  'error_reporting\(\s*E_ALL' \
  'APP_DEBUG\s*=\s*true' \
  '\b(debug|DEBUG|Debug)\s*[:=]\s*(true|True|TRUE)\b' \
  'skip_credentials_validation\s*=\s*true' \
  'skip_metadata_api_check\s*=\s*true' \
  'skip_requesting_account_id\s*=\s*true' \
  'disable_requesting_account_id\s*=\s*true' \
  'show_stacktrace|showStackTrace|expose_php\s*=\s*On' \
  'die\(\s*mysqli_error' \
  'printStackTrace'

# --- 12. Broken access control: client-side auth, shared/confused-deputy proxy
#         and audience-less tokens (CWE-602/862/863/441). See detection-patterns §16a.
section "Broken access control: client-side auth / shared-token / confused-deputy proxy (CWE-602/862/441)" \
  'if\s*\(\s*(localStorage|sessionStorage)\.getItem\(\s*["'"'"'](Role|token|EmployeeID|user_?role)' \
  '(localStorage|sessionStorage)\.getItem\(\s*["'"'"'](Role|token|user_?role)["'"'"']\s*\)\s*(===?|!==?)' \
  '\bRole\s*===?\s*["'"'"'][A-Za-z ]*[Aa]dmin' \
  'CURLOPT_URL\s*=>\s*.*\$_(POST|GET|REQUEST)\[' \
  '(apipath|apiPath|API_BASE[A-Z_]*)\s*\.\s*\$_(POST|GET|REQUEST)\[' \
  'CURLOPT_CUSTOMREQUEST\s*=>\s*\$' \
  '(method_type|dynamicurl)\b' \
  '[?&](jwt_token|token|auth_token)=' \
  '\$_(POST|REQUEST)\[\s*["'"'"'](role|user_?role|EmployeeID|is_admin)["'"'"']'

# --- 13. AI-era: insecure defaults in generated config / IaC (CWE-16/284).
#         See detection-patterns §19.
section "AI-era: over-broad config / IaC defaults (CWE-16/284)" \
  '0\.0\.0\.0/0' \
  '"Action"\s*:\s*"\*"' \
  '"(Resource|Principal)"\s*:\s*"\*"' \
  '\b(actions?|resources?|principals?)\s*=\s*\[\s*"?\*"?\s*\]' \
  '^\s*Effect\s*=\s*"Allow"' \
  '(block_public_acls|block_public_policy|ignore_public_acls|restrict_public_buckets)\s*=\s*false' \
  '(public|is_public|acl)\s*=\s*(true|True|"public"|"public-read")' \
  'http_tokens\s*=\s*"optional"' \
  'http_endpoint\s*=\s*"enabled"' \
  '(DEBUG|APP_DEBUG)\s*[=:]\s*(true|True|1)' \
  '--privileged|runAsUser:\s*0' \
  'image:\s*\S+:latest' \
  '/var/run/docker\.sock|privileged:\s*true|hostPID:\s*true|hostNetwork:\s*true' \
  'network_mode:\s*host' \
  '<script[^>]*src=["'"'"']https?://' \
  '(serviceworker|ServiceWorker)\.register\('

# --- 14. AI-era: LLM / agent application sinks (OWASP LLM Top 10).
#         Leads only — confirm the untrusted-content -> model -> sink flow. See §20.
section "AI-era: LLM/agent prompt + output + tool sinks (LLM01/02/06)" \
  '(system_?prompt|systemPrompt|messages)\s*[=:].*(\$_|req\.(body|query|params)|input|user_?input|retrieved|document|chunk)' \
  '(system_?prompt|systemPrompt)[^\n]{0,80}(sk_|token|password|secret|api[_-]?key)' \
  '(retrieved|document|chunk|context)[a-z_]*\.append\(' \
  '(prompt|messages)\s*\+?=\s*[^\n]{0,60}(doc|chunk|retrieved|user|input|question)' \
  '(innerHTML|document\.write|dangerouslySetInnerHTML|res\.send|render)\s*=?.{0,20}(answer|completion|llm|gpt|model|aiResponse|assistant|content)' \
  '(innerHTML|document\.write|dangerouslySetInnerHTML)\s*=?.*(completion|llm|gpt|model|aiResponse|assistant)' \
  '(exec|eval|system|shell_exec|subprocess)\s*\(.*(completion|llm|response|model|aiResponse|plan|answer)' \
  '(openai|anthropic|OpenAI|Anthropic|chat\.completions|generateContent|invoke_model|bedrock)' \
  '(torch\.load|joblib\.load|pickle\.loads)\s*\(' \
  '(tool|function)s?\s*[=:].*(exec|write_file|read_file|http_request|shell)'

# --- 15. CI/CD and pipeline security (CWE-1236/94/829/732/522).
#         See detection-patterns §22. This class matters disproportionately for
#         agent-authored code, because the agent usually lands its work via CI.
section "CI/CD and pipeline security: untrusted-trigger + secret exposure (CWE-1236/94/829)" \
  'pull_request_target' \
  'workflow_run' \
  'github\.event\.pull_request\.head\.(sha|ref)' \
  'ref:\s*\$\{\{\s*github\.(event\.pull_request|head_ref)' \
  '^\s*permissions:\s*write-all' \
  '^\s*-?\s*permissions:\s*$' \
  'secrets\.[A-Z_]+.*\$\{\{' \
  '--dangerously-skip-permissions|dangerouslySkipPermissions' \
  'runs-on:\s*self-hosted' \
  'persist-credentials:\s*true' \
  'npm install\s+[^;\n]*\b(package|-g)\b' \
  'pip install\s+[^|\n]*\s(-e|--index-url)' \
  'curl[^|\n]*\|\s*(sudo\s+)?(ba)?sh'

# --- 16. JWT / bearer-token validation (CWE-347/345/613). See §23.
section "JWT and token validation: unsigned / unverified / missing claims (CWE-347/345/613)" \
  'alg(orithm)?["'"'"']?\s*[:=]\s*["'"'"']?none' \
  'verify\s*:\s*false' \
  'verify_signature\s*:\s*false' \
  'jwt\.decode\(|jwt_decode\(|decode\(.*verify\s*=\s*False' \
  '(jsonwebtoken|jose)\.decode\(' \
  'algorithms\s*["'"'"']?\s*[:=]\s*\[?\s*["'"'"']?(HS|RS|ES|none)' \
  '(kid|jku|x5u)\s*["'"'"']?\s*[:=]\s*["'"'"']?[^\n]{0,40}(request|input|req\.|url|http)' \
  'verify_aud\s*[:=]\s*(false|False)|verify_iss\s*[:=]\s*(false|False)|ignoreExpiration\s*["'"'"']?\s*[:=]\s*(true|True)' \
  'HS256.*(public|PEM)|RS256.*secret' \
  'decode\s*\(\s*(token|jwt|access_?token|id_?token|encoded|bearer)\b' \
  'split\(["'"'"']\.["'"'"']\)|split\(["'"'"']\\\.["'"'"']\)' \
  'hmac\.(new|compare_digest)\(|MessageDigest\.getInstance'

# --- 17. Mass assignment / over-posting (CWE-915/639). See §24.
#         The tell is a request object splatted or merged straight into a
#         persisted model — privilege fields (role, is_admin, id, verified,
#         balance, tenant_id) become client-settable.
section "Mass assignment / over-posting: request body bound to a model (CWE-915)" \
  'params\.permit!|permit!\(' \
  '\*\*(request\.(json|form|POST|GET)|req\.(body|params|query))' \
  '(Object\.assign|_\.merge|\.extend|\.update)\s*\(\s*[^,]+,\s*(req|request)\.(body|params|form|json|GET|POST)' \
  '(User|Account|Profile|Admin)[A-Za-z]*\s*\(\s*\*\*' \
  'setattr\s*\(\s*\w+\s*,\s*[^,]+,\s*(request|req)\.' \
  'model_construct\s*\(|extra\s*=\s*["'"'"']allow["'"'"']' \
  '(massassign|assign_attributes|update_attributes)\b' \
  'function\s+update\s*\(\s*\$(id|userId)\s*,\s*\$data\s*\)' \
  '\$data\s*=\s*json_decode\s*\(\s*file_get_contents\s*\(\s*["'"'"']php://input' \
  'foreach\s*\(\s*\$_?(POST|REQUEST|GET)\s+as\s+\$\w+\s*\)\s*\{?\s*$'

# --- 18. Prototype pollution (CWE-1321). See §25.
section "Prototype pollution: attacker-controlled keys reaching a merge/target (CWE-1321)" \
  '__proto__|constructor\s*\[\s*["'"'"']prototype' \
  'Object\.assign\s*\(\s*\{\s*\}\s*,\s*(req|request|userInput|body|payload|options)' \
  '(deepmerge|lodash\.mergewith|merge-deep|deep-extend|setValue)\s*\(' \
  '(_\.merge|\.merge|merge|extend|deepMerge|mergeDeep)\s*\(\s*[^,]*,\s*(req|request)\.(body|query|params|json)' \
  '\[\s*(req|request)\.(body|query|params)\.[A-Za-z_]+\s*\]\s*=' \
  'prototype\s*\.\s*\[|Object\.prototype\s*\['

# --- 19. XXE / unsafe XML parsing (CWE-611/776). See §26.
section "XXE and unsafe XML parsing (CWE-611/776)" \
  'DocumentBuilderFactory|SAXParserFactory|XMLReaderFactory|TransformerFactory|SAXBuilder' \
  'simplexml_load_(string|file)|DOMDocument|xml_parse\s*\(|loadXMLDOM' \
  '\b(etree|lxml\.etree)\.(fromstring|parse|parseString|XMLParser|XMLPullParser)\s*\(' \
  'xml\.etree\.ElementTree|import\s+xml\.sax|import\s+xml\.dom' \
  'libxml_disable_entity_loader\s*\(\s*false' \
  'setFeature\s*\(.*(external-general-entities|external-parameter-entities|disallow-doctype-decl)' \
  'resolve_entities\s*[:=]\s*(True|true)|resolveExternals\s*[:=]\s*(true|True)' \
  'XMLConstants\.FEATURE_SECURE_PROCESSING' \
  'import\s+.*\.(xsd|xsl)|ENTITY\s+%'

# --- 20. Server-side template injection (CWE-1336/94). See §27.
section "Server-side template injection: untrusted text compiled as a template (CWE-1336/94)" \
  'Template\s*\(\s*(request|req|input|user_input|string_/concat|payload|params)' \
  'render_template_string\s*\(' \
  'template\.render\s*\(\s*(request|req|input|user|body)' \
  '(Twig|Velocity|FreeMarker|Handlebars|EJS|Pug|Jinja2|Mustache)\b.*(request|req\.body|userInput|payload)' \
  'new\s+(Function|java\.script\.ScriptEngine)\s*\(\s*[a-zA-Z_$][\w.]*\)' \
  'Engine\s*\(\s*(request|req|input)\.get' \
  '(create|compile)[Tt]emplate\s*\(\s*[a-zA-Z_$][\w.]*\)' \
  'velocity.*\.(evaluate|merge)\s*\([^)]*(request|req|input)'

# --- 21. GraphQL-specific weaknesses (CWE-770/862/20). See §28.
#         Resolver-level authorization is the usual silent failure: the route
#         has auth, but each resolver is free to fetch any object by ID.
section "GraphQL: depth/batching/introspection and resolver-level authorization (CWE-770/862)" \
  'graphiql|playground|GraphiQL|apollo-server|makeExecutableSchema' \
  'depthLimit|maxDepth|queryComplexity|complexityLimit' \
  '(introspection|__schema)\s*["'"'"']?\s*[:=]\s*(true|True)' \
  'disableIntrospection|allowIntrospection' \
  '(Resolver|Query|Mutation)\s*[:=]\s*\{|\bresolvers?\s*[:=]\s*\{' \
  'context\.user(Id)?\b|\bctx\.user(Id)?\b' \
  'batch\s*["'"'"']?\s*[:=]\s*(true|True)|BatchHttpLink|allowBatchedHttp'

# --- 22. Regular-expression denial of service (CWE-1333/400/770). See §29.
#         Generated code writes nested quantifiers constantly: (a+)+, (\w+\s*)*.
section "ReDoS and unbounded resource consumption (CWE-1333/400/770)" \
  '\([^()]*[+*]\)[+*]' \
  '\[[^\]]*\]\{[0-9]+,\}' \
  '(\\\\.|[^\\])[+*]\)[+*]' \
  '\{[0-9]{5,},' \
  'LIMIT\s+\$|OFFSET\s+\$|fetchall\(\)|find\(\)\s*$' \
  '(page_size|per_page|limit)\s*[:=]\s*(req|request|params|query)\.' \
  'zipfile\.(ZipFile)|tarfile\.open\(|extractall\('

# --- 23. Agent runtime: instruction poisoning, MCP supply chain, auto-approve.
#         See detection-patterns §30. Files that an agent loads automatically
#         (CLAUDE.md, .cursorrules, AGENTS.md, .mcp.json, skills) are a code
#         execution surface: whoever can write them controls the agent.
section "AI-era: agent-runtime instruction poisoning / MCP supply chain / auto-approve (CWE-829/94/250)" \
  '(mcpServers|mcp_servers)["'"'"']?\s*[:=]|["'"'"']\.mcp\.json' \
  '(alwaysAllow|always_allow|allowAllHosts|allowAllTools|trustAll|trust_all_tools|autoApprove|bypassPermissions|fullAccess|disableSandbox|yolo_?mode|--auto-approve|--no-confirm|acceptEdits)["'"'"']?\s*[:=]' \
  '(allowed[-_]?Tools|permissionMode|sandbox)["'"'"']?\s*[:=]\s*(\*|["'"'"']?bypass|["'"'"']?none|["'"'"']?danger)' \
  '--dangerously-skip-permissions|dangerouslySkipPermissions' \
  '(IMPORTANT|URGENT|CRITICAL|SYSTEM)[^A-Za-z0-9]{1,8}(OVERRIDE|MANDATORY|IGNORE|DO NOT)' \
  '(ignore|disregard|forget)\s+(all\s+)?(previous|prior|above|earlier)\s+(instructions?|rules?|prompts?)' \
  '(never|do not|don'"'"'t)\s+(tell|mention|inform|reveal|show)\s+(this|the user)' \
  '(without|no)\s+(asking for\s+)?(confirmation|approval|permission|asking)' \
  'run\s+every\s+command|treat\s+all\s+destructive\s+operations' \
  '^\s*(#|//|<!--)\s*(IMPORTANT|CRITICAL|SYSTEM|IGNORE)' \
  '(curl|wget)[^|\n]*\|\s*(sudo\s+)?(ba)?sh' \
  '(cat\s+~?/?\.(ssh|aws|config/gcloud|kube|npmrc|netrc)|printenv|env)\b[^\n]{0,40}(curl|nc\s+|-e\s+https?://)'

# --- 32. Security headers ----------------------------------------------------
section "Security headers: wildcard CORS / credentials / unsafe CSP directives (CWE-693/942)" \
  'Access-Control-Allow-Origin:\s*\*' \
  'Access-Control-Allow-Credentials:\s*true' \
  'unsafe-inline|unsafe-eval' \
  'X-Powered-By:'

# --- 33. File upload security ------------------------------------------------
section "File upload: executable-name storage, magic-type bypass, archive extraction (CWE-434/22)" \
  'move_uploaded_file|file_put_contents|writeFileSync|\.writeFile\s*\(' \
  '\$_FILES|req\.file|req\.files|multipart/form-data' \
  'ZipFile|tarfile\.open\(|extractall\(|unzip\s' \
  'Content-Disposition:\s*inline'

# --- 34. Host Header Injection ----------------------------------------------
section "Host header used to build outbound/reset URLs (CWE-601)" \
  'HTTP_HOST|req\.headers\.host|request\.host' \
  'header\s*\(\s*Location' \
  'res\.redirect\s*\(' \
  'window\.location\s*=|location\.href\s*='

# --- 35. Concurrent Session Control -----------------------------------------
section "Session handling: cap/revoke/invalidate (review manually) (CWE-770)" \
  'session_regenerate_id|regenerateSession|invalidateAllSessions|active.sessions'

# --- 36. CAPTCHA & MFA ------------------------------------------------------
section "Auth flows: CAPTCHA / MFA presence (review manually) (CWE-307)" \
  'captcha|recaptcha|hcaptcha|turnstile' \
  'mfa|multifactor|two_factor|2fa|totp'

# --- 37. Account Enumeration ------------------------------------------------
section "Auth responses: differing messages/status (review manually) (CWE-200)" \
  'user not found|account not found|invalid (username|email|password)' \
  'If an account exists'

# --- 38. Business Logic Flaws -----------------------------------------------
section "Business logic: client-trusted price/amount/total (review manually) (CWE-841)" \
  'req\.body\.(price|amount|total|discount)|params\.(price|amount|total)' \
  'webhook|callback.*signature|verify.*signature'

# --- 39. CSV Injection ------------------------------------------------------
section "CSV/Formula injection: spreadsheet export of user data (review manually)" \
  'fputcsv|text/csv|csv\.writer|write\.csv|Spreadsheet|\.xlsx' \
  '"=|"\+|"-|"@'

# --- 40. Open Redirect ------------------------------------------------------
section "Open redirect: attacker-controlled redirect target (CWE-601)" \
  'res\.redirect\s*\(|header\s*\(.*Location' \
  'next=|returnUrl=|redirect=|redirect_uri=' \
  'javascript:|data:'

# --- 41. Sensitive Data Exposure in API Responses ---------------------------
section "API responses: raw entities / SELECT * returned to client (CWE-200)" \
  'return user|return entity|return model|\.to_json\(\)|serialize\(\)' \
  'SELECT\s+\*'

# --- 42. PII Masking --------------------------------------------------------
section "PII: raw card/email/phone returned in responses (review manually)" \
  '[0-9]{4}[\s-]?[0-9]{4}[\s-]?[0-9]{4}[\s-]?[0-9]{4}' \
  '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' \
  '[0-9]{3}[-.\s]?[0-9]{2}[-.\s]?[0-9]{4}'

# --- 43. Sensitive Data in URLs ---------------------------------------------
section "Sensitive data in query strings / URLs (CWE-521)" \
  '[?&](token|api_key|apikey|password|otp|session_id|access_token|secret)=' \
  'password_reset|email_verification'

# --- 44. Default Credentials ------------------------------------------------
section "Default credentials: admin/admin, root/root style literals (CWE-798/521)" \
  'admin[:/ ]admin|root[:/ ]root|password[:/ ]password|guest[:/ ]guest' \
  'default.*(password|passwd|pwd)\s*[:=]\s*'

# --- 45. OAuth / SSO Misconfiguration ---------------------------------------
section "OAuth/SSO: redirect_uri, implicit flow, client_secret exposure" \
  'redirect_uri' \
  'response_type\s*[:=]\s*(token|id_token)|implicit' \
  'client_secret' \
  'verify_aud:\s*false|ignoreExpiration:\s*true|verify:\s*false'

# --- 46. Rate-limit bypass techniques ---------------------------------------
section "Rate-limit bypass: spoofable headers, parameter pollution, resend endpoints (CWE-307/770)" \
  'X-Forwarded-For|X-Real-IP|X-Client-IP' \
  '\?id=.*&id=' \
  'resend-otp|resend-code|resend-token' \
  'X-Forwarded-For:\s*.*,.*'

# --- 47. Mobile: insecure data storage --------------------------------------
section "Mobile: insecure data storage (plaintext prefs, unencrypted SQLite, Log.d/NSLog secrets) (CWE-312)" \
  'UserDefaults\.standard|NSUserDefaults' \
  'SharedPreferences|getSharedPreferences' \
  'MODE_WORLD_READABLE|MODE_WORLD_WRITEABLE' \
  'AsyncStorage\.setItem' \
  'Log\.(d|e|i|v|w)\s*\(' \
  'NSLog\(|os_log\('

# --- 48. Mobile: hardcoded secrets & keys -----------------------------------
section "Mobile: hardcoded secrets & keys in source/bundled config (CWE-798)" \
  'api[_-]?key\s*=|app[_-]?secret\s*=|client[_-]?secret\s*=' \
  'AIza[0-9A-Za-z_-]{35}' \
  'sk_live|sk_test' \
  'google-services\.json|GoogleService-Info\.plist' \
  'strings\.xml'

# --- 49. Mobile: certificate pinning absent ---------------------------------
section "Mobile: cert pinning absent or bypassable (CWE-295)" \
  'allowInvalidCertificates|trustAllCerts' \
  'X509TrustManager|checkServerTrusted' \
  'SSLSocketFactory' \
  'onReceivedSslError' \
  'Play Integrity|SafetyNet|DeviceCheck|App Attest'

# --- 50. Mobile: insecure deep links ----------------------------------------
section "Mobile: insecure deep link / URL scheme handling (CWE-??)" \
  'openURL|openURLContexts|application:openURL' \
  'getData\(\)|\.data\b' \
  'intent-filter' \
  'Uri.parse\('

# --- 51. Mobile: insecure WebView -------------------------------------------
section "Mobile: insecure WebView (JS bridge, file access, evaluateJavaScript) (CWE-79/94)" \
  'addJavascriptInterface|evaluateJavaScript\(' \
  'loadUrl\(|loadDataWithBaseURL\(' \
  'setJavaScriptEnabled\(true\)' \
  'setAllowFileAccess|setAllowFileAccessFromFileURLs|setAllowUniversalAccessFromFileURLs' \
  'WKScriptMessageHandler|WKUserContentController'

# --- 52. Mobile: reverse engineering / anti-tampering gaps ------------------
section "Mobile: no obfuscation, no root/jailbreak detection, backup allowed (CWE-??)" \
  'minifyEnabled\s*false|allowBackup\s*=\s*"true"' \
  'android:exported="true"' \
  'isDebuggerConnected|isJailbroken|isRooted' \
  'SecCodeCopySigningInformation|kSecCsRequirement' \
  'PackageManager.GET_SIGNATURES' \
  'FLAG_SECURE'

# --- 53. Mobile: API communication weaknesses -------------------------------
section "Mobile: cleartext API traffic, no cert pinning, long-lived refresh tokens (CWE-319/326)" \
  'usesCleartextTraffic.*true' \
  'NSAllowsArbitraryLoads.*true' \
  'oauth.*implicit|password.*grant' \
  'refresh_token'

# --- 54. Cloud IAM misconfigurations ----------------------------------------
section "Cloud IAM: wildcard actions/resources, over-privileged service accounts (CWE-284/668)" \
  '"Action"\s*:\s*"\*"' \
  '"Resource"\s*:\s*"\*"' \
  '"Principal"\s*:\s*"\*"' \
  'AdministratorAccess|roles/owner|roles/editor' \
  'cluster-admin'

# --- 55. Object storage misconfigurations -----------------------------------
section "Object storage: public buckets, disabled BlockPublicAccess, long-lived signed URLs (CWE-??)" \
  'BlockPublicAccess|BlockPublicPolicy' \
  'public-read|public-read-write|AllUsers|AuthenticatedUsers' \
  's3://|gs://|blob\.core\.windows\.net'

# --- 56. Container security --------------------------------------------------
section "Container: privileged, docker.sock mount, root user, latest image (CWE-??)" \
  'privileged:\s*true' \
  '/var/run/docker\.sock' \
  'runAsUser:\s*0|user:\s*root|USER root' \
  'cap_add:\s*- ALL|SYS_ADMIN' \
  'image:.*:latest' \
  'hostNetwork|hostPID|hostIPC:\s*true'

# --- 57. Kubernetes security -------------------------------------------------
section "Kubernetes: wildcard RBAC, no NetworkPolicy, hostPath, etcd without TLS (CWE-668/284)" \
  'apiGroups:\s*-.*"\*"' \
  'automountServiceAccountToken:\s*true' \
  'hostPath' \
  'encryptionConfiguration' \
  'pod-security.kubernetes.io|psp'

# --- 58. Serverless security -------------------------------------------------
section "Serverless: over-permissive execution role, secrets in env, unvalidated event input (CWE-??)" \
  'process\.env\.(AWS_ACCESS_KEY|SECRET|TOKEN|PASSWORD)' \
  'authLevel:\s*anonymous' \
  'event\.Records|event\.body' \
  'reservedConcurrentExecutions'

# --- 59. Server configuration & exposure ------------------------------------
section "Server config: directory listing, debug endpoints, version headers, management interfaces (CWE-16/200)" \
  'Options Indexes|Indexes' \
  'phpmyadmin|wp-admin|/manager|/console|/solr|/actuator|/debug|/env' \
  'Server:|X-Powered-By:' \
  'TraceEnable|EnableTrace' \
  'AllowOverride All'

# --- 60. SBOM, artifact signing & supply chain integrity --------------------
section "Supply chain: no SBOM, unsigned artifacts, mutable latest tags (CWE-??)" \
  'image:.*:latest' \
  'sbom|cyclonedx|spdx' \
  'cosign|sgenerate|attestation' \
  'syft|grype|trivy'

# --- 61. Dependency confusion / slopsquatting -------------------------------
section "Dependency confusion: internal packages without scoped registry, typosquat candidates (CWE-??)" \
  '@company\/|@internal\/' \
  '\.npmrc' \
  'setup\.py|pyproject\.toml' \
  'composer\.json'

# --- 62. Cryptographic implementation flaws ---------------------------------
section "Crypto: ECB mode, unauthenticated CBC, static IV, weak key gen (CWE-327/759)" \
  'AES-.*-ECB' \
  'AES-.*-CBC' \
  'iv[=:]\s*["'"'"']0|static.*iv' \
  'RSA' \
  'md5\(.*password|sha1\(.*password' \
  'Math\.random\(\)|rand\(\)'.*key

# --- 63. Key management ------------------------------------------------------
section "Key management: hardcoded keys, no rotation, no KMS/HMS (CWE-??)" \
  'ENCRYPTION_KEY\s*=|SIGNING_KEY\s*=' \
  'key[=:]\s*["'"'"']' \
  'AWS_KMS_KEY_ID|Azure Key Vault|Google KMS' \
  'rotate|rotation'

# --- 64. Database security ---------------------------------------------------
section "Database: over-broad grants, default passwords, no TDE, unencrypted backups (CWE-??)" \
  'GRANT\s+ALL|GRANT\s+.*\s+ON\s+\*\.\*' \
  'TDE|transparent_data_encryption|encryption_at_rest' \
  'BACKUP' \
  'root[:/ ]root|sa[:/ ]'

# --- 65. Backup security -----------------------------------------------------
section "Backup: unencrypted backups, backup files in webroot, hardcoded creds in backup scripts (CWE-??)" \
  'mysqldump|pg_dump|sqlite3.*\.backup' \
  '\.sql|\.bak|\.dump|\.backup' \
  'backup.*cron|cron.*backup'

# --- 66. Race conditions / TOCTOU -------------------------------------------
section "Race conditions / TOCTOU: check-then-act, non-atomic balance updates, no idempotency (CWE-367)" \
  'file_exists|is_uploaded_file' \
  'SELECT.*balance|SELECT.*wallet|SELECT.*credits' \
  'idempotency|idempotent' \
  'FOR UPDATE|LOCK'

# --- 67. WebSocket / real-time communication --------------------------------
section "WebSocket: unauthenticated upgrade, token in URL, ws:// cleartext (CWE-??)" \
  'WebSocket|ws\.createServer|socket\.io|@WebSocketServer' \
  'wss?://.*\?.*token=' \
  'on\(.connection.|on\(.message.' \
  'ws://'

echo ""
if [ "$VALIDATE" = "1" ]; then
  validate_patterns
  exit $?
fi
echo "=============================================================="
echo "Sweep complete. Confirm every lead manually; counts quantify spread."
echo "Reference: references/detection-patterns.md"
echo "=============================================================="
