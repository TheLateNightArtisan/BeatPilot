# Secure-by-Design Guidelines

Full reference for Mode B (Build). Apply these as you write code so the app ships non-vulnerable from day zero. Snippets are copy-ready; adapt to the project's actual stack and conventions (match existing patterns rather than introducing new libraries where possible).

---

## Project initialization (do this before feature code)

1. **`.gitignore` first.** Add `.env`, `.env.*` (except `.env.example`), `*.key`, `*.pem`, credential/service-account files, local DB dumps. Commit this before anything secret-bearing exists.
2. **`.env.example`** with placeholder keys only (no real values) so config shape is documented.
3. **Pin dependencies** to exact/known-good versions. Prefer well-known, actively maintained packages. Watch for typosquatting on install.
4. **CI guardrails:** add secret scanning (gitleaks) and a stack-appropriate SAST/linter to the pipeline so regressions fail the build. Example gitleaks step and SAST tools: PHP → Psalm/PHPStan + `phpcs` security sniffs; JS/TS → `eslint-plugin-security` + `npm audit`; Python → `bandit` + `pip-audit`; Go → `gosec`; Java → `spotbugs`+`find-sec-bugs`.
5. **Framework security features on by default:** CSRF middleware, auto-escaping templates, secure session/cookie config, security headers.

---

## 1. Secrets management

- Read every secret from env/secret store. Never a literal in source, never a `getenv() ?: 'fallback'`.

```php
// GOOD
$dbPass = getenv('DB_PASS') ?: throw new RuntimeException('DB_PASS not set');
```
```js
const dbPass = process.env.DB_PASS;
if (!dbPass) throw new Error('DB_PASS not set');
```
```python
import os
db_pass = os.environ["DB_PASS"]  # KeyError fails fast if unset
```

- Fail closed if a required secret is missing. Rotate on any suspected exposure.

## 2. Database access — always parameterized

```php
// PHP mysqli
$stmt = $conn->prepare("SELECT * FROM users WHERE email = ?");
$stmt->bind_param("s", $email);
$stmt->execute();

// PDO
$stmt = $pdo->prepare("SELECT * FROM states WHERE country_id = :cid");
$stmt->execute(['cid' => $countryId]);
```
```js
// node-postgres
await client.query('SELECT * FROM users WHERE id = $1', [id]);
// Prisma/ORM: use the query builder, never raw string interpolation
```
```python
cur.execute("SELECT * FROM users WHERE id = %s", (user_id,))  # driver param, not %-format
```

Cast integer params even in "unquoted" numeric contexts. Never build SQL/NoSQL filters/LDAP/commands by concatenation.

## 3. Authentication & authorization

- Passwords: `password_hash($pw, PASSWORD_DEFAULT)` + `password_verify()` (bcrypt/argon2). Never MD5/SHA1.
- Constant-time secret comparison: `hash_equals($expected, $given)` / `crypto.timingSafeEqual(...)`.
- Authenticate the real credential, from the server side — never compare two copies of the same constant.
- Authorize every object access (ownership check) to prevent IDOR.
- Session: regenerate ID on login, short idle timeout, invalidate on logout.

```php
if (!hash_equals($expectedToken, $providedToken)) { http_response_code(401); exit; }
```

### Authorization lives on the server — never on the client

- **Decide access server-side, per endpoint, per object**, from the **validated token's own role claim**. Never authorize from a role/user-id field in the request body, a query param, a cookie value the client can set, or `localStorage`/`sessionStorage`.
- Client-side role checks (`if (localStorage.Role === 'admin')`, hiding menu items) are **UX only**. The user controls client storage; treat anything there as an untrusted hint, never an authorization decision.

### Multi-portal / shared-backend / shared-token systems

When several front-ends (customer, partner, admin, …) share one backend/database — a very common and legitimate architecture — the shared DB is fine, but you **must** add two controls or any one portal's token becomes a skeleton key to all of them:

1. **Bind every token to an audience/scope.** Issue tokens with an `aud`/`scope` claim naming the portal(s) and role set the token is valid for. Each backend endpoint rejects a token whose audience doesn't include it. A customer-portal token then cannot call admin endpoints even if routed through a shared proxy.
2. **Authorize per endpoint from that token.** Every `dynamicurl`/route checks the token's validated role against an allow-list for that operation. "Authenticated" is not "authorized."

```
# Conceptual: a thin API proxy must allow-list, not blindly forward.
# BAD  (confused deputy): upstream = apipath + request.body.dynamicurl; method = request.body.method; attach bearer; forward.
# GOOD: op = request.body.op;
#       (path, method) = SERVER_ALLOWLIST[portal][op]  # 403 if op not allowed for this portal/role
#       verify token.aud includes this portal AND token.role may perform op
#       then forward with server-pinned path + method.
```

- Prefer the token in an `HttpOnly`, `Secure`, `SameSite` cookie scoped to the proxy origin, not `localStorage`. Never pass tokens in URL query strings (logs/history/`Referer` leak them).
- If the shared user record can carry multiple roles across portals, authorize against the role **relevant to the portal the request came from**, not "any role the user has," and never the highest role by default.
- Audit **every** sibling app directory: copy-paste portals duplicate the same gap.

## 4. OTP / tokens

- Generate with a CSPRNG: `random_int(100000, 999999)`, `crypto.randomInt(100000, 1000000)`, Python `secrets`.
- Store **hashed** server-side with a short TTL and an attempt counter; lock out after N failures; invalidate on success.
- **Never** return the OTP/token in a response body. Never log it.
- Always run server-side verification; never trust a client-echoed value or a hardcoded test constant.

## 5. Input validation & output encoding

- Validate at the boundary: type, length, range, format, enum allow-list. Reject by default (fail closed).
- Encode on output for the exact context: HTML body, HTML attribute, JS, URL, CSS. Prefer auto-escaping templates; treat any raw/unescaped render as a documented, reviewed exception.
- Allow-list, don't deny-list (e.g. `lang` ∈ {`en`,`hi`,`kn`}).

```php
echo htmlspecialchars($name, ENT_QUOTES, 'UTF-8');            // HTML/attribute
echo rawurlencode($param);                                    // URL/query
echo htmlspecialchars($_SERVER['PHP_SELF'], ENT_QUOTES);      // never echo PHP_SELF raw
```

## 6. Transport security

- TLS verification always ON for outbound calls. Never set `VERIFYPEER=false` / `verify=False` / `rejectUnauthorized:false`. Supply a CA bundle if needed.
- Enforce HTTPS; set HSTS. Cookies: `Secure`, `HttpOnly`, `SameSite=Lax/Strict`.
- Security headers: `Content-Security-Policy` (tight `script-src`, avoid `unsafe-inline`), `X-Content-Type-Options: nosniff`, `X-Frame-Options`/frame-ancestors, `Referrer-Policy`.

## 7. CSRF & CORS

- CSRF tokens on all state-changing requests (or framework CSRF middleware enabled, not excluded).
- CORS: explicit origin allow-list of known front-ends. Never `*` on authenticated/sensitive routes, and never `*` with `Allow-Credentials: true`. Restrict methods/headers.

## 8. SSRF / outbound requests / proxies

- Never forward a client-controlled URL/path/method/body to an internal service with a privileged token.
- Expose a fixed set of server-defined operations; map client intent to a server-chosen URL + method.
- Validate/strip `../` and absolute URLs; disable follow-redirects for server-side fetches; restrict outbound to an allow-listed host set.

## 9. Crypto

- Use authenticated encryption (AES-GCM) or a vetted library (libsodium). Random IV/nonce per message — never a hardcoded IV. Keys from a KDF/secret store, never `md5(key)`.
- Don't invent crypto; follow the current SDK guidance for payment/third-party integrations.

## 10. Sessions and tokens

Session cookies are the most common target after login, and the failure modes are quiet.

- `HttpOnly` (no JS access), `Secure`, `SameSite=Lax` or `Strict`. Use the `__Host-` cookie prefix where the framework supports it, which makes the browser refuse a cookie that is not `Secure`, not `Path=/`, and has no `Domain`.
- **Never store the session or access token in `localStorage`.** Any XSS becomes full session theft; an `HttpOnly` cookie is not readable by injected script. (This pairs with §5: XSS + `localStorage` token is a session-theft chain.)
- Regenerate the session ID on login **and** on privilege change, to prevent session fixation.
- Short idle and absolute timeouts; invalidate server-side on logout (deleting the cookie alone leaves a valid token).
- Decide session vs JWT deliberately. Server-side sessions are revocable and simpler to authorize; stateless JWTs are not. Do not ship a JWT with a multi-day expiry and no revocation path.

### JWT verification — configure the verifier, do not trust the issuer

- **Pin `algorithms` server-side.** Never take the allowed algorithm from the token; otherwise `{"alg":"none"}` and RS256→HS256 key confusion both bypass verification.
- Verify the signature, **then** validate `aud`, `iss`, `exp`, and `nbf`. Missing `aud` is a cross-service authentication bypass.
- Resolve `kid` only from a server-side allow-list. Never use a token-supplied `kid`/`jku`/`x5u` to build a fetch URL — that is SSRF, and a symmetric key the attacker chose satisfies the signature.
- Asymmetric signing, short `exp`, and a revocation path (`jti`) for anything that must be killable.
- Rotate keys; scope each signing key to one environment and purpose.

## 11. Data binding — never let the client choose the fields

Mass assignment is the default failure of generated CRUD code.

- Bind an explicit **allow-list** of fields per endpoint. Everything not on the list is ignored, not "handled later".
- Keep privilege and ownership fields off the client-writable set entirely: `role`, `is_admin`, `is_staff`, `verified`, `id`, `tenant_id`, `owner_id`, `balance`, `role_id`, `subscription_tier`.
- Never do `User(**request.json)` / `Object.assign(user, req.body)` / `params.permit!`.
- In multi-tenant systems, set `tenant_id` server-side from the session. If a query does not scope by tenant, one missing filter exposes another tenant's data.
- Reject unknown fields rather than ignoring them silently — an unexpected field in the body is worth logging.

## 12. Parsing and templating — treat every parser as a code path

- **XML:** use `defusedxml` (Python) or explicitly disable DOCTYPE and external entities. Do not parse externally-supplied XML with a default parser. Also applies to SVG, OOXML, SAML, SOAP.
- **Templates:** the template must be a server-side constant; user input goes in as a *variable*. Never build template source from request data (`Template(user_input)`, `render_template_string(f"...{x}...")`). If templates must be dynamic, sandbox the engine.
- **Archives:** cap total uncompressed size and file count, and reject entries containing `../` (zip-slip) before extracting.
- **Regex:** never apply a nested-quantifier pattern (`(a+)+`, `(\w+\s*)*`, `.*.*=.*`) to untrusted input. Generated code writes these by accident; rewrite or add a timeout.
- **GraphQL:** authorize in every resolver (deny by default), cap depth and complexity, clamp pagination server-side, turn introspection off in production, and rate-limit per operation rather than per request.
- **Untrusted object shapes (JavaScript):** reject `__proto__`, `constructor`, and `prototype` keys before any recursive merge; use `Object.create(null)` for key maps.

## 13. Logging and monitoring

If a breach cannot be detected, the severity of everything else is theoretical.

- Log authentication outcomes (`auth.success`, `auth.failure`), account lockout, token issue/revoke, privilege and role changes, admin actions, data export, and access denials — **including the failure path**, which is the one developers skip.
- Every entry carries: timestamp, correlation/request ID, actor identity, action, target, outcome.
- **Never log** passwords, tokens, cookies, `Authorization` headers, session IDs, full card numbers, or unnecessary PII. Sanitizing before logging is a code change, not a log-level change.
- Escape user-controlled values written into logs so nobody can forge log lines or break a SIEM parser.
- Ship to append-only storage outside the application's trust boundary — an attacker with app access should not be able to delete the evidence.
- Alert on the signals that matter: repeated auth failures from one source, privilege changes, new admin accounts, bulk reads, and outbound data egress.

## 14. CI/CD and supply chain

- `pull_request` for untrusted code. `pull_request_target` runs with base-repo secrets — never check out the PR head in it.
- Explicit least-privilege `permissions:` on every job; never rely on the default token scope.
- Pin third-party actions to a commit SHA, not a tag (tags are mutable).
- Pass secrets via `env:` or an `inputs:` on a reusable workflow, never interpolated into `run:` where logs and fork PRs can see them.
- `persist-credentials: false` unless the job needs git push.
- Commit the lockfile; install with the reproducible path (`npm ci --ignore-scripts`, `pip install --require-hashes`) so a transitive `postinstall` cannot execute.
- Keep secret scanning and SAST in the pipeline from commit 1.

## 15. Containers and infrastructure

- Never mount the Docker socket into an application container — it is root on the host.
- `cap_drop: [ALL]`, `read_only: true`, `no-new-privileges`, `runAsNonRoot`, and a pinned image digest instead of `:latest`.
- Secrets via the platform's secret mechanism or mounted files, never plain `ENV` (which is readable via the process environment and in image layers).
- Ingress and security groups scoped to what is needed, not `0.0.0.0/0`.
- Least-privilege cloud IAM: no `Action: "*"` with `Resource: "*"`, and never the cloud provider's own credential-validation bypass flags.
- Third-party browser scripts pinned with Subresource Integrity.

## 16. Working with coding agents

If you or an agent are reviewing code with an autonomous tool, the tool is part of your threat model.

- Give the agent **least privilege**: confirm before writes and commands, scope tools and paths, and never let it read credentials it does not need. Avoid permission-bypass or auto-approve modes in shared or unattended environments.
- Treat agent-instruction files as reviewed code: `CLAUDE.md`, `AGENTS.md`, `.cursorrules`, `.cursor/rules/`, `.clinerules/`, `.kiro/steering/`, `.windsurf/rules/`, `.github/instructions/`. A pull request that adds one is a pull request that can instruct your agent.
- Pin MCP servers to exact versions or local paths, scope filesystem servers to the narrowest directory, and review the server config as carefully as a dependency manifest. Tool descriptions are prompt text — they are an injection channel.
- Verify generated dependencies, generated security controls, and generated authorization before trusting them. See §11 and §21 below.

## 17. Error handling, logging, surface

- Production: `display_errors=Off`, `APP_DEBUG=false`, generic error responses; log details server-side only.
- Never echo tokens, cookies, raw upstream responses, or stack traces to clients.
- Keep dead/test/backup/duplicate scripts out of the deployable tree. Serve only the public webroot; keep `.env`/config/secret-bearing scripts outside it.
- Rate-limit auth/OTP/token/expensive endpoints; add account lockout.

## 18. AI-assisted development hygiene (when you or an agent generate code)

- **Verify every suggested dependency before install.** Confirm the package exists on the official registry, is the intended project (watch for typosquats/look-alikes), is maintained, and pin the exact version. Never paste-run a generated `npm/pip/composer install` without reading the package list. Hallucinated names are an active supply-chain attack vector.
- **Don't trust generated security controls at face value.** Re-derive and test any generated auth/authorization/validation/crypto. Generated comments ("// securely verifies the token") are not evidence. Trace it server-side.
- **Scan generated scaffolding for secrets and over-broad defaults** before committing: config, `docker-compose`, IaC, seed/example files. Replace real-looking keys and default admin creds; tighten `0.0.0.0/0`, `*` IAM, public buckets, `DEBUG=true`.
- **Fill the gaps the model skipped:** input validation, error/failure paths, authorization on *every* endpoint it touched (not just the one in the prompt), and resource/rate limits.
- **Watch for specification gaming.** When code "implements" a control, confirm the control is on the request path, enforced server-side, not bypassable via an alternate entry point, and not disabled by a default-permissive branch or a swallowed exception. A control that exists but is never called, or is called only from the UI, is the most common way generated code looks secure and is not. Also check whether a "fix" removed an auth/validation call to make a test pass. See `references/detection-patterns.md` §44.
- **Quantify and fix spread:** if a flawed pattern was generated once, assume it was copied; grep for siblings and fix all.

## 19. AI/LLM features (when the app embeds an LLM, agent, or RAG)

Follow the OWASP Top 10 for LLM Applications. Secure defaults:

- **Separate instructions from untrusted data.** Never concatenate user input, retrieved documents, web/file/email content, or tool output into the instruction portion of a prompt. Keep system instructions fixed server-side; pass untrusted content as clearly delimited data the model is told to treat as untrusted. Assume indirect prompt injection via retrieved/RAG content *will* happen.
- **Treat model output as untrusted input at every sink.** Encode for HTML, parameterize for SQL, never `exec`/`eval` it, never fetch a model-produced URL server-side without SSRF controls, never write it to an unchecked path. (Reuse the §2/§5/§8-equivalent sink protections.)
- **Least-privilege tools + human-in-the-loop.** Expose the smallest possible tool set to an agent; allow-list operations; scope each tool's credential; require explicit human approval for high-impact actions (money, deletes, outbound mail, infra changes). Never give an agent a broad shared admin token.
- **Keep secrets out of prompts and system prompts.** No API keys/credentials/authorization rules embedded in prompt text. Enforce authorization in code, not in the prompt (guardrails-in-prompt are bypassable by jailbreak).
- **Redact sensitive data before sending to third-party models;** disclose/limit what leaves your trust boundary; avoid logging raw sensitive prompts.
- **Verify the model/data supply chain.** Pin and verify model sources; avoid `pickle`/`torch.load` from untrusted origins (deserialization RCE); vet RAG corpora.
- **Cap consumption.** Enforce token, rate, and cost limits per user/session to prevent denial-of-wallet and DoS.

---

## Per-endpoint checklist (run before marking a feature done)

For every new route/handler, confirm:

- [ ] Authenticated if it returns private data or changes state.
- [ ] Authorized **server-side**, at the object level (ownership/role), from the validated token — not from client storage or a request-body role field.
- [ ] The authorization check runs on this path and cannot be reached around it via GraphQL, a CLI, a webhook, or another service.
- [ ] Fields bound from the request come from an **allow-list**; `role`, `is_admin`, `id`, `tenant_id`, and `balance` are not client-writable.
- [ ] If multi-portal/shared-token: the token's audience/scope is checked and the endpoint is on the server-side allow-list for this portal+role (no client-chosen path/method forwarded).
- [ ] All input validated (type/range/format/enum) and allow-listed.
- [ ] All DB/queries parameterized; no string-built queries/commands.
- [ ] All output encoded for its context; no raw/unescaped render of untrusted data.
- [ ] Session/token issued correctly: rotated on login, `HttpOnly`+`Secure`+`SameSite`, and **not** in `localStorage`. If JWT: `alg` pinned, `aud`/`iss`/`exp` validated, revocation path exists.
- [ ] CSRF protection for state changes; CORS scoped if cross-origin.
- [ ] No secrets in code; config from env.
- [ ] Outbound calls verify TLS and don't forward client-controlled targets; SSRF responses cannot reach cloud metadata.
- [ ] Any XML is parsed with external entities disabled; any template is a server-side constant, not built from input.
- [ ] Errors are generic to the client; no sensitive data in responses/logs.
- [ ] The security-relevant events for this endpoint are logged (success **and** failure) without credentials or tokens, and the logs are tamper-resistant.
- [ ] Rate-limited if it's auth/OTP/expensive, and pagination/limit is clamped server-side.
- [ ] A test covers at least one abuse case (e.g. injection payload rejected, unauthorized access denied) — and the test asserts the *requirement*, not the implementation.
- [ ] Any dependency added for this feature was verified (real package, maintained, pinned) — not accepted on an AI suggestion alone.
- [ ] If it calls an LLM/agent: untrusted/retrieved content is kept out of the instruction context; model output is sanitized for its downstream sink; tools are least-privilege with human-in-the-loop for high-impact actions; no secrets in the prompt; token/cost limits set.

After the feature: run `scripts/scan.sh` on the changed paths and resolve any true positives before shipping. If this project has git history and secrets were ever involved, also run `scripts/scan-history.sh` — a deleted secret is still in every clone.

---

## 17. Additional secure-by-design controls (checklist items not covered above)

Apply these alongside the per-endpoint checklist. Each maps to a numbered item in `/var/www/projects/SECURITY_CHECKLIST.md`.

### 17.1 Security headers (checklist #1)
Set on every response, ideally in one central middleware/web-server config:
- `Strict-Transport-Security: max-age=31536000; includeSubDomains` (add `preload` when ready).
- `Content-Security-Policy`: default-src 'self'; no `unsafe-inline`/`unsafe-eval` for scripts (use nonces/hashes); `frame-ancestors 'none'` or `'self'`; `object-src 'none'`.
- `X-Frame-Options: DENY` or `SAMEORIGIN`; `X-Content-Type-Options: nosniff`.
- `Referrer-Policy: strict-origin-when-cross-origin` or `no-referrer`.
- `Permissions-Policy: camera=(), microphone=(), geolocation=()` (disable unused features).
- `Cross-Origin-Opener-Policy: same-origin`.
- CORS: explicit origin allow-list, never `*` on authenticated routes, never reflect `Origin`, never `*` with `Allow-Credentials: true`.
- Remove version-revealing headers (`Server`, `X-Powered-By`).

### 17.2 File upload security (checklist #7, #8, #9)
- Allow-list extensions by the **final** extension (`.jpg`, `.png`, `.pdf`); reject double extensions (`file.php.jpg`) and null bytes.
- Rename to random server-generated names; store outside the web root or on object storage with execution disabled.
- Verify type by **magic bytes / server MIME detection**, never the client `Content-Type` header; content must match extension; strip image metadata; antivirus scan if available.
- Serve with `Content-Disposition: attachment` and correct `Content-Type`.
- Clamp max size on frontend **and** backend **and** web server/proxy; limit files per request; guard against zip bombs on extraction.

### 17.3 Host header injection (checklist #21)
- Never build absolute URLs or reset links from the `Host` header; use a configured base URL.
- Validate `Host` against an allow-list; reject unknown hosts.

### 17.4 Concurrent session control (checklist #15)
- Cap active sessions per user (e.g. 1 or a small fixed number); on new login beyond the cap, terminate the oldest or deny.
- Let users view and revoke active sessions; invalidate all sessions on password change.

### 17.5 CAPTCHA and MFA (checklist #16)
- CAPTCHA on login/signup/forgot-password/OTP (after a few failures); verify the token **server-side**.
- MFA mandatory for admin/privileged accounts. Rate-limit OTP; OTPs single-use and short-lived.

### 17.6 Account enumeration (checklist #36)
- Identical generic messages + same status code + similar response time for login, signup, forgot password and OTP (e.g. "If an account exists, an email has been sent").
- Combine with rate limiting and CAPTCHA.

### 17.7 Business logic flaws (checklist #33)
- Compute price, discount, tax and totals server-side from the database; never trust client-sent amounts.
- Validate quantity ranges and stock limits; enforce workflow order server-side (payment before confirmation).
- Verify payment webhook amounts with a signature-verified gateway callback.

### 17.8 CSV injection (checklist #30)
- When exporting to CSV/Excel, prefix cells starting with `=`, `+`, `-`, `@`, tab or carriage return with a single quote `'`.
- Quote all fields and escape embedded quotes; validate such characters at input.

### 17.9 Open redirect (checklist #34)
- Redirect only to relative paths or a server-whitelisted domain; reject `//evil.com`, `https://evil.com`, `javascript:`.
- Prefer server-mapped redirect IDs/keys over full URLs.

### 17.10 Sensitive data exposure in API responses (checklist #40)
- Return explicit DTOs/serializers with only required fields; never return raw DB entities.
- Never include password hashes, secrets, tokens or internal flags; list/search APIs must not expose other users' data.

### 17.11 PII masking (checklist #41)
- Mask PII server-side by default (`XXXXXX4321`, `r****@mail.com`); not only via frontend CSS/JS.
- Full values only to authorized users, with such access logged. Never store full card numbers/CVV (PCI DSS).

### 17.12 Sensitive data in URLs (checklist #42)
- Never put tokens, passwords, OTPs, session IDs, API keys or PII in URLs/query strings; use POST body or headers.
- Unavoidable links (email verification): short-lived, single-use tokens, with `Referrer-Policy` set.

### 17.13 Default credentials (checklist #44)
- No default/sample/test accounts in production; force password change on first admin login.
- Change defaults on databases, admin consoles, message queues, caches and devices; disable unused default accounts.

### 17.14 OAuth / SSO (checklist #39)
- `redirect_uri` matched exactly (no wildcards/partial); verify `state` (CSRF) and `nonce` (OIDC).
- Authorization Code flow with PKCE; no implicit flow.
- Validate ID token signature, `iss`, `aud`, `exp`; SAML signatures verified; client secrets server-side only.

