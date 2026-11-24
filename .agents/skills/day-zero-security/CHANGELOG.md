# Changelog

All notable changes to this project are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed — Phase 1: Reorganized detection taxonomy by domain (v1.4.0)

- Restructured `references/detection-patterns.md` from a flat list with duplicate section numbers into **10 domain-organized modules with 76 detection categories** (§1–§76), eliminating the duplicate §32–§45 numbering collision between web, mobile, and API classes.
- **Domain 1 — Web Applications (§1–§15):** injection, auth bypass, hardcoded secrets, XSS, SSRF, TLS, weak RNG, weak crypto, CSRF, CORS, command injection, deserialization, path traversal, rate limiting, error disclosure.
- **Domain 2 — Access Control, Auth & Sessions (§16–§22):** IDOR, multi-portal/shared-token, deps/config, logging, session control, CAPTCHA/MFA, account enumeration (§22 added).
- **Domain 3 — Web App Configuration & Input (§23–§28):** security headers, file upload, host header injection, CSV injection, open redirect, rate-limit bypass techniques (§28 added).
- **Domain 4 — REST/GraphQL APIs (§29–§39):** mass assignment, prototype pollution, XXE, SSTI, GraphQL, resource exhaustion, API inventory/shadow APIs, object property authz, sensitive business flows, unsafe API consumption, API misconfiguration.
- **Domain 5 — AI/LLM & Agent Security (§40–§44):** hallucinated deps, insecure IaC defaults, LLM/agent risks, agent-runtime attacks, specification gaming.
- **Domain 6 — Mobile Applications (§45–§54):** insecure data storage, hardcoded mobile secrets, cert pinning, deep links, WebView, reverse engineering, mobile API comms, iOS-specific, Android-specific, cross-platform framework risks (§54 added).
- **Domain 7 — Infrastructure, Cloud & Server Config (§55–§61):** cloud IAM, object storage, containers, Kubernetes, serverless (§59 added), server config, directory listing/debug (§61 added).
- **Domain 8 — CI/CD & Supply Chain (§62–§64):** pipeline security, SBOM/artifact signing (§63 added), dependency confusion/slopsquatting (§64 added).
- **Domain 9 — Cryptography & Database (§65–§68):** crypto implementation (§65 added), key management (§66 added), database security (§67 added), backup security (§68 added).
- **Domain 10 — Additional Web/API (§69–§76):** race conditions/TOCTOU (§69 added), WebSocket/real-time (§70 added), business logic abuse (§71 added), enhanced info disclosure (§72 added), default credentials (§73 added), OAuth/SSO (§74 added), PII masking (§75 added), sensitive data in URLs (§76 added).

### Added — Phase 2: New detection categories

- §28 Rate-limit bypass techniques (header manipulation, IP rotation, parameter pollution)
- §29–§39 Expanded API Top 10 2023 coverage (API inventory, object property authz, sensitive business flows, unsafe consumption, API misconfiguration)
- §54 Cross-platform framework risks (React Native/Flutter bridges)
- §59 Serverless security (event injection, over-permissive roles, temp storage)
- §61 Directory listing & debug endpoints
- §63 SBOM, artifact signing & supply chain integrity
- §64 Dependency confusion / slopsquatting
- §65 Cryptographic implementation (padding oracles, IV/nonce reuse, ECB, weak key gen)
- §66 Key management (hardcoded keys, no rotation, HSM/KMS gaps)
- §67 Database security (encryption at rest, DBA config, excessive privileges, backup encryption)
- §68 Backup security (unencrypted backups, backup exposure, retention policies)
- §69 Race conditions / TOCTOU
- §70 WebSocket / real-time communication
- §71 Business logic abuse
- §72 Enhanced information disclosure via error messages
- §73 Default credentials
- §74 OAuth / SSO misconfiguration
- §75 PII masking in UI and responses
- §76 Sensitive data in URLs / query parameters

### Changed — tooling & docs

- Updated all section-number cross-references in `SKILL.md`, `references/secure-by-design.md`, `docs/HOW-TO-USE.md`, and `references/report-template.md` to match the new domain-based numbering.
- `scripts/scan.sh` expanded from 23 sections / 245 patterns to **59 sections / 343 patterns**, adding detection for: rate-limit bypass (§46), mobile (§47–§53), cloud IAM (§54), object storage (§55), containers (§56), Kubernetes (§57), serverless (§58), server config (§59), SBOM/signing (§60), dependency confusion (§61), crypto implementation (§62), key management (§63), database security (§64), backup security (§65), race conditions (§66), WebSocket (§67).
- `docs/HOW-TO-USE.md` category table expanded to list all 59 scan.sh sections.
- `scripts/selftest.sh` unchanged — all 38 regression checks still pass on both engines.

### Changed — Phase 3: Structured testing workflow (v1.4.0)

- Restructured `SKILL.md` Mode A from A1–A6 into a formal **six-phase testing workflow**: Phase 1 Reconnaissance, Phase 2 Static Analysis, Phase 3 Configuration Audit, Phase 4 Dynamic & Manual Penetration Testing, Phase 5 Validation & Chaining, Phase 6 Reporting (+ Phase 6a remediation).
- Added **technology-specific checklists** for PHP/Laravel, Node.js/Express, Databases, and Mobile (iOS/Android) covering stack-specific secure defaults and verification items.
- Phase 4 includes a manual test case table (SQLi, auth bypass, XSS, SSRF, IDOR, mass assignment, rate-limit bypass, business logic, mobile, WebSocket, crypto, backup) and tool recommendations per domain.
- Phase 5 includes a named attack-chain table mapped to end-state severity and the highest-leverage fix per chain.
- Report template guidance: fill §14 (Coverage/blind spots) every time, record fix verification log with actual commands run.

### Changed — Phase 4: Severity classification & reporting (v1.4.0)

- Added **Informational** severity level to the rubric in `references/detection-patterns.md` (configuration observations, best-practice deviations, confirmed-negatives that document coverage).
- Added **exploitability × business impact matrix** (4×4 grid: Trivial/Easy/Moderate/Hard exploit × Low/Medium/High/Critical impact) for cross-checking severity assignments.
- Added **evidence requirements** section: every finding must include file:line, code snippet (redacted), source→sink trace, precondition, confidence, remediation, and verification.
- `references/report-template.md`: findings-by-severity table now includes **Informational**; findings table adds **OWASP (Web / API / Mobile)** mapping column; individual finding template adds **Source → sink trace** and **Confidence** fields; §4 renamed to "Medium / Low / Informational findings"; filling guidance updated for all five severity levels and OWASP mapping.
- `SKILL.md` Phase 6 updated to use all five severity levels and cross-check against the impact matrix.

### Changed — Phase 5: Validation & Maintenance (v1.4.0)

- `scripts/selftest.sh` expanded from **38 to 76 assertions**, adding regression coverage for all 22 new scan.sh sections: mobile (§47–§53: AndroidManifest exported components, allowBackup, cleartext traffic, UserDefaults, NSLog), cloud (§54–§59: privileged container, docker.sock, root user, wildcard RBAC, hostPath, automountServiceAccountToken, serverless process.env), CI/CD (§62–§64: image latest tag, @company/ scoped package), cryptography (§65–§66: AES-ECB, static IV, RSA, md5 password KDF, hardcoded key), database (§67: GRANT ALL), backup (§68: mysqldump, .sql file), race conditions (§69: SELECT balance TOCTOU), WebSocket (§70: WebSocket server, token in URL, ws:// cleartext), business logic (§71: client-trusted price, amount), default credentials (§73: admin/admin, root/root), OAuth/SSO (§74: redirect_uri, implicit flow), PII masking (§75: card number, email), sensitive data in URLs (§76: ?token=, ?password=).
- `scripts/scan.sh` fixes: added `android:exported="true"` to mobile anti-tampering section; fixed static IV pattern to match YAML colon syntax (`iv[=:]`); added `key[=:]` to key management patterns; fixed PII patterns to use `[0-9]` instead of `\d` (not supported by `grep -E`).
- `examples/example-app.sh` added 17 new intentionally vulnerable fixture files covering mobile, cloud/IaC, CI/CD, cryptography, database, backup, race conditions, WebSocket, business logic, default credentials, OAuth/SSO, PII masking, and sensitive data in URLs.
- `docs/HOW-TO-USE.md` CI section updated: scanner now covers 59 sections / 343 patterns; added selftest as a CI job; updated self-test row to reflect 76 assertions.


## [1.3.0]

An independent expert review found real gaps in coverage — several high-frequency
bug classes with no section at all, no chaining *method*, and scanner rules that
returned zero hits on textbook vulnerabilities. This release closes them.

### Added — vulnerability classes with no prior coverage

- **§18 Logging & monitoring failures (OWASP A09).** The only OWASP 2021 category
  previously missing. Covers absent auth/privilege-change logging, CWE-532
  credential leakage into logs, log forgery, and alerting gaps.
- **§19 CI/CD and pipeline security.** `pull_request_target` + checkout of the PR
  head, secrets interpolated into `run:`, unpinned actions, `persist-credentials`,
  self-hosted runners. Highest-value class for agent-authored code, since the agent
  lands its work through CI.
- **§20 JWT and bearer-token validation.** `alg:none`, RS256→HS256 confusion,
  missing `aud`/`iss`/`exp` validation, `kid`/`jku` SSRF, missing revocation. The
  skill's own §16a argued from `aud` claims while nothing checked the verifier.
- **§21 Mass assignment / over-posting (CWE-915).** Previously absent; defeats the
  authorization checks this skill asks for, since the check runs on a client-mutated
  object.
- **§22 Prototype pollution (CWE-1321).**
- **§23 XXE and unsafe XML parsing (CWE-611).**
- **§24 Server-side template injection (CWE-1336).**
- **§25 GraphQL** — resolver-level authorization, depth/complexity, introspection,
  batching.
- **§26 Resource exhaustion** — ReDoS, unbounded queries, archive bombs.
- **§30 Agent-runtime attacks.** Instruction poisoning via files an agent auto-loads
  (`CLAUDE.md`, `.cursorrules`, `AGENTS.md`, …), MCP supply chain and tool-description
  injection, permission-bypass and auto-approve modes.
- **§31 Specification gaming / intent divergence.** The general form of the
  plausible-but-wrong-authorization problem: controls that exist but are off the
  request path, client-side, bypassable via an alternate entry point, disabled by a
  default-permissive branch, or deleted to make a test pass.

### Added — method

- **Chaining is now a procedure, not a paragraph.** `SKILL.md` Mode A gains step
  A5: list each finding's precondition and capability, test pairs, re-derive severity
  from the **end state**, and name the single link whose removal breaks the chain.
  Backed by a named-chain table and a dedicated **§5 Attack chains** section in the
  report template.
- **SSRF severity escalation.** Reaching cloud instance metadata
  (`169.254.169.254`, IMDSv1) or a container's Docker socket makes an SSRF **Critical**
  — cloud account takeover or host root — not High.
- **Report template: §14 Coverage, blind spots, and what was NOT assessed**, plus a
  fix-verification log that records the command actually run rather than a claim.
- **Report template: "Commit audited"** in the header, since findings describe one
  revision only.

### Added — tooling

- **`scripts/scan-history.sh`.** Sweeps every reachable git revision for secrets,
  because a credential deleted from the working tree is still in every clone, fork
  and the remote. Redacts values in its own output so results are safe to paste.
- **`DZS_VALIDATE=1` on `scan.sh`.** Compiles every pattern against the engine that
  will actually run it and reports unsupported syntax.
- **`scripts/selftest.sh`** extended to 38 assertions, covering all 23 detection
  sections across both engines, plus the history scanner (including a redaction
  assertion).
- **New fixtures** in `examples/example-app.sh`: JWT, mass assignment + prototype
  pollution + SSTI + XXE + ReDoS, CI/CD pipeline, agent workspace (rules poisoning,
  `.mcp.json`, permission bypass), and GraphQL.

### Changed

- `references/detection-patterns.md` reorganised: 20 → **31 classes**, covering all
  of OWASP Top 10 2021. AI-era classes renumbered to §27–§31.
- `references/secure-by-design.md`: 12 → **19 sections**, adding sessions/JWT, data
  binding, parsing and templating, logging and monitoring, CI/CD and supply chain,
  containers, and working with coding agents.
- Per-endpoint checklist extended for field allow-listing, alternate entry points,
  JWT verification, XML/template safety, logging, and server-clamped pagination.
- CI: added regex-portability and doc/code-sync checks; `selftest.sh` now gates on
  failure instead of relying on exit status alone.

### Fixed

- **`scan.sh` silently failed on non-portable regex.** Lookaheads and non-capturing
  groups `(?:…)` compile on neither engine — `grep -E` warns on stderr and then never
  matches, turning a detection into a permanent false negative. Two such patterns
  were introduced and caught before release; a CI check now prevents recurrence.
- **Secret detection regression.** A previous change replaced a key-name pattern
  with a variable-assignment pattern, so `api_token: "…"` and `bearer_token = "…"`
  in YAML/JSON config were missed. Both shapes are now present.
- **CI pipeline detection had no patterns at all** despite CI being the highest-risk
  surface for agent-authored code.
- `scan-history.sh`: `git log -S` was used with regex patterns. `-S` takes a *fixed
  string*, so it searched for the literal text `AKIA[0-9A-Z]{16}` and never matched
  anything. Corrected to `-G`, which takes a regex.
- `scan-history.sh`: `git log -G` selects commits and then prints their entire diff,
  so unrelated added lines were being reported as credentials. Lines are now
  re-filtered after extraction, and file paths are tracked per hunk.
- Removed an em-dash character class from a pattern; multibyte character classes are
  locale-dependent and unreliable in `grep -E`.

## [1.2.0]

### Added

- **Mode C — AI-era overlay.** A distinct lens applied on top of Mode A and B for
  codebases written by an AI assistant ("vibe-coded") and for apps that embed
  LLMs, agents, or RAG. Covers the predictable systematic gaps in generated code
  (plausible-but-wrong authorization, happy-path-only code, hallucinated and
  typosquatted dependencies, secrets in generated scaffolding, copy-paste
  amplification, over-permissive defaults, insecure glue).
- `references/detection-patterns.md` §16/§16a — broken access control, including
  client-side-only auth and shared-token / confused-deputy proxies.
- `references/detection-patterns.md` §18 — hallucinated, typosquatted
  ("slopsquatting"), and outdated dependencies.
- `references/detection-patterns.md` §19 — over-broad generated config and IaC.
- `references/detection-patterns.md` §20 — LLM/agent risks mapped to the
  **OWASP Top 10 for LLM Applications**.
- `scripts/scan.sh` detection sections 12–14 covering access control, generated
  config/IaC, and LLM prompt/output/tool sinks.
- `scripts/selftest.sh` — regression test asserting the scanner detects the known
  fixture vulnerabilities; run in CI.
- `docs/HOW-TO-USE.md` — per-agent installation and usage guide.
- `examples/` — an intentionally vulnerable PHP app and scaffolding generator
  used as the scanner's test corpus. The generator emits PHP, Python, Node,
  Terraform, and LLM/RAG samples, each annotated with its CWE / OWASP LLM IDs.
- Community health files: `CONTRIBUTING.md`, `SECURITY.md`,
  `CODE_OF_CONDUCT.md`, `CHANGELOG.md`, issue and PR templates.
- `.gitleaks.toml` — narrowly scoped allowlist for the intentional-vuln
  fixtures, so the rest of the repository stays protected by push protection.

### Changed

- **Public release preparation.** Documentation, CI, and metadata restructured for
  a public repository.
- `README.md` rewritten: removed duplicated sections, replaced absolute local
  filesystem paths with portable commands, and added badges and a project layout.
- `examples/README.md` — all `/var/www/...` absolute paths replaced with
  repo-relative commands.
- **Core principles are now explicit** in `SKILL.md`: static analysis is
  non-destructive, evidence over assertion, trace the full source → sink flow,
  secrets must be rotated *and* removed, and secret values are never echoed.

### Fixed

- `scripts/scan.sh` — the ripgrep engine no longer skips hidden and gitignored
  files. ripgrep hides dotfiles and honours `.gitignore` by default, which meant
  `.env`, dotfile config, and CI definitions were silently never scanned. Now
  passes `--hidden --no-ignore` so both engines behave like `grep -R`.
- `scripts/scan.sh` — secrets detection no longer misses `$db_pass = '...'` /
  `$db_user = '...'`. The pattern matched the words `password`/`pwd` but not the
  very common abbreviated variable names `pass`/`user`, so PHP and shell
  credential assignments were missed.
- `scripts/scan.sh` — added a pattern for SQL keywords and variables interpolated
  into the *same* quoted string (e.g.
  `$query = "SELECT … WHERE u = '$username'"`), which previously matched only
  when a query call and the interpolation appeared on one line.
- `scripts/scan.sh` — added a pattern for `echo`/`print` of a string containing
  both an HTML tag and a variable, the most common hand-rolled XSS shape.
- `scripts/scan.sh` — **SSRF:** added Node/Python outbound-request patterns
  (`https.get(var)`, `requests.get(var)`, `fetch(\`${...}\`)`,
  `url = req.query.url`). The category previously only covered PHP's `curl` and
  `file_get_contents`, so it returned zero hits on an obvious Node SSRF.
- `scripts/scan.sh` — **IaC wildcards:** added Terraform/HCL forms
  (`actions = ["*"]`, `resources = ["*"]`, `Effect = "Allow"`,
  `block_public_* = false`, `http_tokens = "optional"`). Only the JSON IAM shape
  was matched, so every Terraform finding was missed.
- `scripts/scan.sh` — **debug disclosure:** added `debug = True`,
  `skip_credentials_validation`, `skip_metadata_api_check`,
  `show_stacktrace`, and `expose_php = On`.
- `scripts/scan.sh` — **hardcoded secrets:** added `sk_live_/sk_test_` and
  `gh[pousr]_` token shapes.
- `scripts/scan.sh` — **LLM sinks:** added patterns for a secret embedded in a
  system prompt, RAG context concatenated into a prompt, and model output
  reaching `render()`/`res.send()`.
- `scripts/scan.sh` — **CORS:** added `allowedOrigins`, and the common
  `cors({ origin: true })` / `origin: true` permissive configuration.
- `examples/example-app.sh` — fixed an unterminated here-document that made
  `bash -n` emit a warning and would fail CI's lint step.
- `examples/example-app.sh` — removed hardcoded absolute paths and added a guard
  that refuses to write inside the skill directory. The old version wrote to
  `/var/www/html/day-zero-security/examples/README.md` and would have
  **overwritten the repository's own README** with a stale generated copy.
- CI no longer hardcodes the machine-local path `/var/www/html/day-zero-security`;
  every step runs against the checked-out workspace.
- CI dropped unrelated Node/Python/Go setup steps that added no value.

## [1.0.0]

### Added

- Initial skill: `SKILL.md` with Mode A (audit) and Mode B (build
  secure-by-design).
- `references/detection-patterns.md` — vulnerability taxonomy with CWE and
  OWASP Top 10 mappings, per-language sink lists, true/false-positive criteria,
  and a severity rubric.
- `references/secure-by-design.md` — secure defaults with copy-ready snippets
  per language and a per-endpoint checklist.
- `references/report-template.md` — the audit report structure.
- `scripts/scan.sh` — read-only detection sweep using ripgrep, falling back to
  `grep -R`.

[Unreleased]: https://github.com/TheLateNightArtisan/day-zero-security/compare/v1.3.0...HEAD
[1.3.0]: https://github.com/TheLateNightArtisan/day-zero-security/releases/tag/v1.3.0
[1.2.0]: https://github.com/TheLateNightArtisan/day-zero-security/releases/tag/v1.2.0