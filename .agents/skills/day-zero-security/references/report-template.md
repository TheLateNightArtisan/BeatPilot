# Security Audit Report Template

Fill this in for Mode A audits. Replace `{{placeholders}}`. Keep secret values redacted. Mark every finding **Confirmed** or **Suspected**. Delete sections that genuinely do not apply, but prefer noting "none found" over silent omission (coverage builds trust).

---

```markdown
# Security Audit Report — {{project name}}

**Repository:** `{{repo}}`
**Audit date:** {{YYYY-MM-DD}}
**Audit type:** Full-repository static security assessment (day-zero / novel vulnerability focus)
**Methodology:** Non-destructive static analysis only. No application code or configuration was modified. No live/destructive testing was performed. All secrets are redacted in this report.
**Commit audited:** `{{sha}}` — findings describe this revision only.

> **Confidence legend**
> **Confirmed** = direct code-level evidence read during this audit.
> **Suspected** = pattern strongly indicates the issue but requires runtime verification (endpoint reachability, deployment config).

---

## 1. Executive Summary

{{2–4 paragraphs: what the app is, its architecture and trust boundaries, where the real risk concentrates, and the overall risk verdict. Note any mixed modern/legacy split. State blast radius of shared secrets. Give an overall risk rating.}}

### Findings by severity

| Severity | Count |
|----------|-------|
| Critical | {{n}} |
| High | {{n}} |
| Medium | {{n}} |
| Low | {{n}} |
| Informational | {{n}} |
| **Total** | **{{n}}** |

## Findings table (summary)

| ID | Title | Severity | Category / CWE | OWASP (Web / API / Mobile) | Primary location | Confidence |
|----|-------|----------|----------------|----------------------------|------------------|------------|
| F-01 | {{title}} | {{sev}} | {{CWE-xxx}} | {{A03 / API3 / M2}} | `{{path:line}}` | {{Confirmed/Suspected}} |

---

## 2. Scope & Methodology

- **Architecture:** {{how the pieces fit; what is a front-end vs backend vs microsite; shared trust boundaries}}
- **In scope:** {{dirs/files}}
- **Technique:** manual static review + flow tracing (route → handler → sink → response), pattern sweeps for injection/secrets/TLS/RNG/encoding, git-tracking checks. No code executed against live systems; no data modified; no credentials used.
- **Tech stack observed:** {{frameworks, languages, integrations, versions}}
- **Ownership / change constraints:** {{vendor "do-not-modify" code, out-of-scope backends, etc.}}

---

## 3. Critical / High findings

### F-01 — {{title}} ({{Severity}})
**Category:** {{CWE-xxx name}} · OWASP {{Web Axx / APIx:2023 / Mobile Mx}}.
**Affected:** `{{path:line}}` {{+ other locations / count of duplicates}}.
**Root cause:** {{why it is vulnerable}}
**Source → sink trace:** {{attacker-controlled input → intermediate steps → dangerous sink}}
**Preconditions:** {{reachability/auth needed, if any}}
**Attack scenario:** {{concrete step-by-step exploitation; example payload if useful}}
**Impact:** {{confidentiality/integrity/availability + data at risk}}
**Confidence:** {{Confirmed / Suspected}}
**Evidence (verbatim, short — secrets redacted):**
```{{lang}}
{{<= a few lines of the vulnerable code}}
```
**Remediation:** {{specific fix; preferred secure pattern}}
**Verification:** {{how to confirm the fix works — grep returns no matches / payload no longer works / build passes / re-run scripts/scan.sh on changed paths}}

### Fix verification log (fill in when applying fixes)

| Finding | Fix applied | Verified how | Result |
|---|---|---|---|
| F-01 | {{one-line description}} | {{the exact command or test run}} | {{confirmed / still failing / needs runtime}} |

{{Only claim a fix is verified if you actually re-ran something. An unverified fix is a hypothesis, not a remediation.}}

{{repeat for each Critical/High finding}}

---

## 4. Medium / Low / Informational findings

{{Same structure as §3, can be more concise. One short paragraph per finding is fine. Informational findings document configuration observations and confirmed-negatives that show coverage.}}

---

## 5. Attack chains — read this before the findings list

A chain is where the real severity lives. Each chain below has already been reasoned through; rate it from its **end state**, not from its links.

| # | Chain | Findings | End state | Severity | Break it by fixing |
|---|-------|----------|-----------|----------|-------------------|
| CH-1 | {{e.g. SSRF + reachable instance metadata}} | F-04, F-11 | {{cloud account compromise}} | {{Critical}} | {{F-11}} |
| CH-2 | {{}} | | | | |

**Highest-leverage single fix:** {{which single finding, if fixed, breaks the most chains}}

{{If no chains exist, say so explicitly and name the combinations you tested and ruled out. "No chains identified" is a stronger statement than silence, because it means you looked.}}

## 6. Potential novel / zero-day candidates

{{Be honest. Most findings map to known classes and are NOT novel. Call out only genuinely uncommon compositions or latent/process defects, and say explicitly what still needs runtime validation. Do not inflate standard bugs into "zero-days".}}

## 7. Authentication & authorization review
{{auth model, session/cookie hardening, authZ/IDOR gaps, lockout/rate limiting}}

## 8. API & input-security review
{{input validation posture, superglobal/raw-input usage, CORS, trusted-proxy/IP spoofing}}

## 9. File upload / storage review
{{upload handlers, path traversal, webroot exposure, static-file serving safety — note positives}}

## 10. Dependency & configuration review
{{dep versions vs advisories, minimum-stability, duplicate/vendored libs, CORS/throttle/debug config, git hygiene}}

## 11. Secrets / sensitive-data review

| Secret (by key) | Location (representative) | Committed to git? |
|-----------------|---------------------------|-------------------|
| {{KEY_NAME}} | `{{path}}` | {{Yes/No}} |

{{Note PII handled and which findings expose it. Quantify secret spread (file counts). ALL exposed secrets require rotation.}}

## 12. Security recommendations
{{Numbered, highest-leverage first: rotate secrets, centralize secret mgmt, parameterize SQL, fix auth, lock down transport/CORS/throttle, harden OTP, remove dead scripts, add CI secret-scanning + SAST.}}

## 13. Prioritized remediation plan

**P0 — Immediate (hours–days):** {{auth bypass, public SQLi, secret rotation, SSRF proxy}}
**P1 — Short term (1–2 weeks):** {{TLS verify, CSRF, CORS, throttling, password hashing, RNG}}
**P2 — Medium term (2–6 weeks):** {{webroot cleanup, dead-script removal, error disclosure, CSP}}
**P3 — Ongoing:** {{CI secret scanning + SAST, dependency monitoring, standardize secret store}}

## 14. Coverage, blind spots, and what was NOT assessed

A report that never states its limits reads as complete coverage. It is not, and a static audit genuinely cannot see some things. Fill this in every time.

**Assessed in depth**

| Area | Depth | Notes |
|---|---|---|
| {{e.g. auth/session}} | {{full / partial / names only}} | {{entry points traced to sinks}} |

**Not assessed, and why**

| Area | Reason | Risk left unexamined |
|---|---|---|
| {{e.g. mobile client}} | {{out of scope — no source access}} | {{client-side storage, certificate pinning}} |
| {{e.g. WAF/CDN rules}} | {{not visible in repo}} | {{rate limiting and WAF rules are compensating controls}} |
| {{e.g. infra / cloud IAM}} | {{no IaC in repo; needs deploy access}} | {{blast radius of a compromise}} |
| {{e.g. third-party services}} | {{black box}} | {{what they do with PII}} |
| **Runtime behaviour** | static analysis only | {{CSRF token issuance, actual authz enforcement at runtime, race conditions}} |
| **Dependency CVEs** | {{names reviewed, versions not cross-checked against advisories}} | {{known-vulnerable transitive packages}} |

**Explicit limitations of this method**
- Static analysis cannot confirm reachability, so Suspected findings need runtime verification.
- Git history was swept for secrets; deleted branches and force-pushed refs were not read.
- Regex detection is recall-oriented by design. Absence of a finding is not evidence of absence.

## 15. Files / components reviewed
{{list, grouped by subsystem; include deep-scan coverage and confirmed-negatives}}
```

---

## Filling guidance

- **IDs are stable:** `F-01`, `F-02`, … Reference them in the plan and summary.
- **Short evidence only:** a few lines max; never paste large blocks and never a real secret value.
- **One finding per distinct root cause.** If the same bug is copy-pasted across N files, it is one finding with a quantified spread, not N findings.
- **Every finding needs a verification step** so the fix can be proven.
- **Separate severity from confidence.** A Critical can be Suspected (e.g. depends on a backend ACL you couldn't see) — say so.
- **Use all five severity levels:** Critical, High, Medium, Low, Informational. Cross-check assignments against the exploitability × business impact matrix in `references/detection-patterns.md`. When in doubt, rate by the end state of the most realistic chain.
- **Map each finding to OWASP:** include the Web (Axx), API (APIx:2023), and/or Mobile (Mx) mapping where applicable.
- **Include source → sink trace** in every finding: attacker-controlled input → intermediate steps → dangerous sink. A pattern match without a confirmed trace is a lead, not a finding.
- **Chains are their own section (§5), not a footnote.** Rate them from the end state, and name the link whose removal breaks each one.
- **Fill §14 every time.** "What I could not see, and the risk that leaves unexamined" is the most useful paragraph in the report for whoever acts on it.
- **Never report a fix as verified unless you re-ran the verification.** Record the command, not a claim.
