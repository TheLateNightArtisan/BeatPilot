# How to use Day Zero Security

This guide covers installing the skill in your agent and actually using it.

- [What you're installing](#what-youre-installing)
- [Installation](#installation)
  - [Method 1 — skills-native agents (recommended)](#method-1--skills-native-agents-recommended)
  - [Method 2 — rules-based agents](#method-2--rules-based-agents)
  - [Method 3 — no install at all](#method-3--no-install-at-all)
- [Using the skill](#using-the-skill)
  - [Mode A — audit](#mode-a--audit)
  - [Mode B — build secure-by-design](#mode-b--build-secure-by-design)
  - [Mode C — the AI-era overlay](#mode-c--the-ai-era-overlay)
- [Prompt cookbook](#prompt-cookbook)
- [Using the scanner directly](#using-the-scanner-directly)
- [Try it on the vulnerable example](#try-it-on-the-vulnerable-example)
- [Adding it to CI](#adding-it-to-ci)
- [Adding the secure defaults to a new project](#adding-the-secure-defaults-to-a-new-project)
- [Troubleshooting](#troubleshooting)
- [FAQ](#faq)

---

## What you're installing

```
day-zero-security/
├── SKILL.md                              # the skill: modes + workflow
├── references/
│   ├── detection-patterns.md             # taxonomy, sinks, severity rubric, CWE/OWASP maps
│   ├── secure-by-design.md               # secure defaults + per-endpoint checklist
│   └── report-template.md                # the audit report layout
├── scripts/
│   ├── scan.sh                           # read-only detection sweep
│   └── selftest.sh                       # proves the scanner still works
├── adapters/                             # rules files for non-skills-native agents
├── examples/                             # an intentionally vulnerable app (test corpus)
└── docs/HOW-TO-USE.md                    # this file
```

`SKILL.md` is the skill. Everything else is optional support material that the
skill tells your agent when to read.

Requirements: **bash 3.2+**, and **ripgrep** (`rg`) if you want the scanner —
it falls back to `grep -R` without it. No runtime, no dependencies, no install
step. There is no `package.json` or `requirements.txt` by design.

---

## Installation

Pick the section that matches your agent.

### Method 1 — skills-native agents (recommended)

These agents understand the open Agent Skills standard: they read a `SKILL.md`
directory and load it **only when it is relevant**. No adapter, no rules file,
no permanent context cost.

#### Claude Code / Claude

```bash
# Personal — available in every project on this machine
mkdir -p ~/.claude/skills
cp -r day-zero-security ~/.claude/skills/day-zero-security

# ...or per-project, and commit it so your team gets it too
mkdir -p .claude/skills
cp -r day-zero-security .claude/skills/day-zero-security
```

Then invoke it as `/day-zero-security`, or just ask a security question and let
Claude load it automatically based on the skill description.

If you created the skills directory after starting a session, run
`/reload-skills`.

#### OpenCode

```bash
# Project
mkdir -p .opencode/skills
cp -r day-zero-security .opencode/skills/day-zero-security

# ...or global, for every project
mkdir -p ~/.config/opencode/skills
cp -r day-zero-security ~/.config/opencode/skills/day-zero-security
```

Load it by ID with `@day-zero-security`, or let OpenCode advertise it
automatically. OpenCode also reads `.claude/skills` and `.agents/skills`, so a
Claude-style install works in OpenCode too.

#### Any other agent

If it looks for `skills/<name>/SKILL.md`, copy the directory into that location.
The skill is deliberately tool-agnostic — it says "run `scripts/scan.sh`" and
"read `references/detection-patterns.md`", and resolves those relative to its own
directory.

**Prefer a symlink if you want to track updates:**

```bash
ln -s /path/to/day-zero-security ~/.claude/skills/day-zero-security
```

### Method 2 — rules-based agents

Cline, Kiro, Cursor, Windsurf, Antigravity, and GitHub Copilot load rule files
from a fixed directory. The rule files always go into the system prompt, so we
install a short adapter that points at a vendored copy of the skill.

**Step 1 — vendor the skill into your project** (commit it, so your team shares
one version):

```bash
mkdir -p .agents/skills
cp -r /path/to/day-zero-security .agents/skills/day-zero-security
```

**Step 2 — copy the adapter** for your agent into place:

```bash
# Cline
mkdir -p .clinerules
cp adapters/cline/day-zero-security.md .clinerules/

# Kiro  (frontmatter: inclusion: always — always loaded)
mkdir -p .kiro/steering
cp adapters/kiro/steering/day-zero-security.md .kiro/steering/

# Cursor (frontmatter: description + globs)
mkdir -p .cursor/rules
cp adapters/cursor/rules/day-zero-security.mdc .cursor/rules/

# Windsurf (frontmatter: trigger)
mkdir -p .windsurf/rules
cp adapters/windsurf/rules/day-zero-security.md .windsurf/rules/

# Antigravity
mkdir -p .agent/rules
cp adapters/antigravity/rules/day-zero-security.md .agent/rules/

# GitHub Copilot (applies when matching your file globs)
mkdir -p .github/instructions
cp adapters/copilot/instructions/day-zero-security.instructions.md .github/instructions/

# AGENTS.md standard (Cline, Kiro, and others)
cp adapters/agents-md/AGENTS.md ./AGENTS.md
```

Each adapter assumes the skill is at `.agents/skills/day-zero-security/`, so run
Step 1 first. Full details and per-agent notes: [`adapters/README.md`](../adapters/README.md).

### Method 3 — no install at all

Works with any LLM, including ones with no skill or rules system at all.

Paste the body of `SKILL.md` into your agent's system prompt, custom
instructions, or project instructions, and tell it the skill's reference files
are at the path where you cloned this repo.

Minimum viable version — append this to your agent's instructions:

> Before doing security work, read `SKILL.md` in the Day Zero Security repo and
> follow it. It defines an audit mode, a secure-build mode, and an AI-era
> overlay. Its rules are non-negotiable: static analysis only, never echo secret
> values, every finding needs file + line evidence, report before fixing, and
> rotate *and* remove any committed secret.

This is worse than Methods 1 and 2 — no progressive loading, so the references
never get pulled in on demand — but it is honest about that rather than
pretending otherwise.

---

## Using the skill

Ask your agent in plain language. The skill description carries the trigger
phrases, so a natural question is enough.

### Mode A — audit

Use this when an application already exists.

```
Audit this application for security vulnerabilities. Start by identifying the
stack and the trust boundaries, then work through the skill's workflow. Mark
every finding Confirmed or Suspected and give me file and line evidence. Don't
change any code yet.
```

The agent should:

1. **Scope** — read manifests, identify the stack, map where input enters and
   where it reaches dangerous sinks.
2. **Detect** — run `scripts/scan.sh`, or apply the patterns from
   `references/detection-patterns.md` with its own search tool.
3. **Confirm** — read every hit and trace source → sink. This step is the
   difference between a real audit and a grep. A pattern match is not a finding.
4. **Rank and report** — severity from the rubric, CWE and OWASP Top 10 IDs, then
   `references/report-template.md`.
5. **Remediate** — only if you ask. Then re-run the sweep and the build/tests.

### Mode B — build secure-by-design

Use this when starting something new. The point is to avoid creating the
vulnerability.

```
I'm starting a new Express + Postgres API. Apply the secure-by-design defaults
from the skill as you scaffold it — parameterised queries, no secrets in source,
auth on every data-returning endpoint — and walk me through the per-endpoint
checklist before we finish each route.
```

### Mode C — the AI-era overlay

Not a separate mode — applied *on top of* A or B. Use it when the code was
written by an AI assistant, or the app embeds an LLM, agent, RAG, or
tool-calling.

```
This codebase was written with an AI assistant. Audit it, and weight your
suspicion toward the things generated code systematically gets wrong —
authorization checks that look real but gate nothing, missing error branches,
hallucinated dependencies, secrets in generated config.
```

```
This app has a RAG pipeline and a tool-calling agent. Review it against the
OWASP LLM Top 10. I especially want to know about indirect prompt injection
through retrieved documents, what happens to model output before it reaches
innerHTML or a shell command, and what the agent can actually do.
```

### Prompt cookbook

| Goal | Prompt |
|---|---|
| Full audit | `Audit this repo for security vulnerabilities. Confirm each lead by tracing source to sink, and give me a prioritized fix plan.` |
| One class of bug | `Find every SQL injection in this codebase. For each one, tell me the entry point, the sink, and why the input is attacker-controlled.` |
| Auth review | `Review all authentication and authorization in this app. Pay attention to checks that authenticate but never authorize, and to missing object-level checks (IDOR).` |
| Secrets | `Find every hardcoded credential in this repo. Report them by key name only — never echo the value. Then give me a rotation checklist.` |
| Pre-merge review | `Review my current diff for security regressions before I open the PR. Only look at the diff and the files it touches.` |
| Review AI code | `This code was AI-generated. Review it for the security mistakes AI code systematically makes. Treat every security control as unproven until you trace it.` |
| LLM feature | `Review my LLM integration. Map findings to the OWASP LLM Top 10. Treat all model output as untrusted input at every sink.` |
| Fix what you found | `Fix the critical and high findings from your audit. Before each fix, tell me the tradeoff. Rotate every secret you touch — removing the line is not enough.` |
| Secure a new project | `I'm scaffolding a new project. Set up the security guardrails from the skill first: gitignore, .env.example, dependency pinning, secret scanning in CI.` |
| Onboard the skill | `Read the Day Zero Security skill and summarize what it will make you do differently when writing code here.` |

---

## Using the scanner directly

You do not need an agent to use `scan.sh`. It is a self-contained read-only
sweep.

```bash
# Scan the current directory
./scripts/scan.sh

# Scan a specific target
./scripts/scan.sh /path/to/your/app

# Just one category
./scripts/scan.sh . | sed -n '/Hardcoded secrets/,/^$/p'

# Show only the hit counts, for a quick triage
./scripts/scan.sh . | grep '^## '

# Force the grep fallback even if ripgrep is installed
DZS_FORCE_GREP=1 ./scripts/scan.sh .

# Check that every regex compiles on this engine (CI runs this)
DZS_VALIDATE=1 ./scripts/scan.sh .
```

### Sweep git history too

```bash
./scripts/scan-history.sh                # the current repository
./scripts/scan-history.sh ../other-repo  # any repository
./scripts/scan-history.sh . --max-commits 200
```

`scan.sh` reads the working tree, so it cannot see a credential that was committed
and later deleted — which is still in every clone, every fork, and the remote.
`scan-history.sh` walks every reachable revision instead, and **redacts values in its
own output**, so the result is safe to paste into a ticket.

The order that actually reduces risk:

1. **Rotate** the credential. It is already compromised; history rewriting does not
   un-leak it, and forks, clones and CI caches keep their copies.
2. Remove it from the current tree and commit that.
3. Purge history (`git filter-repo`, BFG) and force-push.
4. Revoke derived credentials — tokens, keys and sessions minted with the exposed
   secret stay valid until explicitly revoked.

Deleting the line is not remediation. Rotation is.

**Requirements:** bash. ripgrep is used when available, otherwise `grep -R`.
`scan-history.sh` additionally needs `git`.

**What it is:** a lead generator. It prints `file:line:match` grouped into 59
sections, mapped to CWE and OWASP (including OWASP LLM Top 10, OWASP API Top 10
2023, OWASP Mobile Top 10).

**What it is not:** a vulnerability scanner. It does not understand data flow, so
it cannot tell whether input reaching a sink is attacker-controlled. Every hit
must be confirmed by reading the code. Treat output as a worklist, not a verdict.

Categories swept:

| # | Category | CWE / reference |
|---|---|---|
| 1 | SQL injection — interpolated queries | CWE-89 |
| 2 | Hardcoded secrets and credentials | CWE-798 |
| 3 | Auth bypass / weak comparison | CWE-287, 697 |
| 4 | XSS — unescaped output | CWE-79 |
| 5 | SSRF — outbound request from input | CWE-918 |
| 6 | Insecure TLS / cert verification disabled | CWE-295 |
| 7 | Weak randomness for security use | CWE-330, 338 |
| 8 | Weak crypto / password hashing | CWE-327, 759, 916 |
| 9 | Permissive CORS | CWE-942 |
| 10 | Command injection / dynamic code exec | CWE-78, 94, 502 |
| 11 | Error and debug disclosure | CWE-209, 489 |
| 12 | Broken access control — client-side auth, shared-token / confused-deputy proxy | CWE-602, 862, 441 |
| 13 | Over-broad generated config / IaC, container escape, CDN integrity | CWE-16, 284, 250, 829 |
| 14 | LLM/agent prompt, output, and tool sinks | OWASP LLM01, LLM02, LLM06 |
| 15 | **CI/CD and pipeline security** — `pull_request_target`, event-derived refs, secrets in `run:` | CWE-1236, 94, 829, 522 |
| 16 | **JWT and token validation** — unsigned, unverified, missing `aud`/`exp` | CWE-347, 345, 613 |
| 17 | **Mass assignment / over-posting** — request body bound to a model | CWE-915, 639 |
| 18 | **Prototype pollution** — attacker keys into a deep merge | CWE-1321 |
| 19 | **XXE and unsafe XML parsing** | CWE-611, 776 |
| 20 | **Server-side template injection** — untrusted text compiled as a template | CWE-1336, 94 |
| 21 | **GraphQL** — resolver-level authz, depth, introspection, batching | CWE-770, 862 |
| 22 | **ReDoS and unbounded resource consumption** | CWE-1333, 400, 770 |
| 23 | **Agent runtime** — instruction poisoning, MCP supply chain, permission bypass | CWE-829, 94, 250 |
| 32 | Security headers — wildcard CORS, unsafe CSP, missing HSTS | CWE-693, 942 |
| 33 | File upload — executable storage, archive extraction, inline disposition | CWE-434, 22 |
| 34 | Host header injection — reset links from Host header | CWE-601 |
| 35 | Concurrent session control — cap, revoke, invalidate | CWE-770 |
| 36 | CAPTCHA & MFA presence | CWE-307 |
| 37 | Account enumeration — differing messages/status | CWE-200 |
| 38 | Business logic flaws — client-trusted price/amount/total | CWE-841 |
| 39 | CSV/Formula injection — spreadsheet export | CWE-?? |
| 40 | Open redirect — attacker-controlled redirect target | CWE-601 |
| 41 | Sensitive data exposure in API responses — raw entities, SELECT * | CWE-200 |
| 42 | PII masking — raw card/email/phone in responses | CWE-200 |
| 43 | Sensitive data in URLs / query parameters | CWE-521 |
| 44 | Default credentials — admin/admin, root/root style literals | CWE-798, 521 |
| 45 | OAuth/SSO misconfiguration — redirect_uri, implicit flow, client_secret | CWE-?? |
| 46 | Rate-limit bypass — spoofable headers, parameter pollution, resend endpoints | CWE-307, 770 |
| 47 | Mobile: insecure data storage — plaintext prefs, unencrypted SQLite | CWE-312, 922 |
| 48 | Mobile: hardcoded secrets & keys in source/bundled config | CWE-798 |
| 49 | Mobile: cert pinning absent or bypassable | CWE-295 |
| 50 | Mobile: insecure deep link / URL scheme handling | CWE-?? |
| 51 | Mobile: insecure WebView — JS bridge, file access | CWE-79, 94 |
| 52 | Mobile: no obfuscation, no root/jailbreak detection, backup allowed | CWE-?? |
| 53 | Mobile: cleartext API traffic, long-lived refresh tokens | CWE-319, 326 |
| 54 | Cloud IAM — wildcard actions/resources, over-privileged service accounts | CWE-284, 668 |
| 55 | Object storage — public buckets, disabled BlockPublicAccess | CWE-?? |
| 56 | Container — privileged, docker.sock mount, root user, latest image | CWE-?? |
| 57 | Kubernetes — wildcard RBAC, no NetworkPolicy, hostPath | CWE-668, 284 |
| 58 | Serverless — over-permissive execution role, secrets in env | CWE-?? |
| 59 | Server config — directory listing, debug endpoints, version headers | CWE-16, 200 |
| 60 | SBOM, artifact signing & supply chain integrity | CWE-?? |
| 61 | Dependency confusion / slopsquatting | CWE-?? |
| 62 | Cryptographic implementation — ECB, static IV, weak key gen | CWE-327, 759 |
| 63 | Key management — hardcoded keys, no rotation, no KMS | CWE-?? |
| 64 | Database security — over-broad grants, no TDE, unencrypted backups | CWE-?? |
| 65 | Backup security — unencrypted backups, backup files in webroot | CWE-?? |
| 66 | Race conditions / TOCTOU — check-then-act, non-atomic updates | CWE-367 |
| 67 | WebSocket — unauthenticated upgrade, token in URL, ws:// cleartext | CWE-?? |

### Safety properties

`scan.sh` is designed to be run against code you do not trust:

- It only reads files. It never writes, moves, or deletes anything in the target.
- It never executes, sources, or imports anything it finds.
- It never follows a URL or a credential it discovers.

The one thing to manage is **output sensitivity**: hits can contain fragments of
the secrets being detected. Redact values before pasting output into an issue,
a chat, or a public CI log.

---

## Try it on the vulnerable example

`examples/vulnerable-app/` is an intentionally insecure PHP app used as the
scanner's test corpus. **Do not deploy it.** It contains hardcoded credentials,
SQL injection, reflected XSS, unrestricted file upload, and directory
disclosure.

```bash
git clone https://github.com/TheLateNightArtisan/day-zero-security.git
cd day-zero-security

# Prove the scanner works
./scripts/scan.sh examples/vulnerable-app

# Prove the regression test passes (now 76 checks across both engines)
./scripts/selftest.sh
```

Expected output for the fixture:

```
## SQL injection: interpolated/concatenated queries (CWE-89)  (2 hit(s))
examples/vulnerable-app/index.php:24:    $query = "SELECT * FROM users WHERE username = '$username' AND password = '$password'";
examples/vulnerable-app/index.php:25:    $result = mysqli_query($conn, $query);

## Hardcoded secrets / credentials (CWE-798)  (3 hit(s))
examples/vulnerable-app/index.php:8:$db_user = 'admin';
examples/vulnerable-app/index.php:9:$db_pass = 'supersecret123';

## XSS: unescaped output (CWE-79)  (1 hit(s))
examples/vulnerable-app/index.php:37:    echo "<div class='message'>$message</div>";
```

A good first exercise: ask your agent to audit the fixture and compare its
report against what you see here. If it calls everything a critical finding
without tracing input to sink, it is pattern-matching rather than auditing.

---

## Adding it to CI

Two layers are useful: catch problems in *other* code, and keep this repo's own
tooling honest.

### In your own project

Use the scanner to gate pull requests. It is read-only, so it is safe to run on
untrusted forks. The regex scanner covers **59 detection sections / 343 patterns**
spanning web, API, mobile, cloud/IaC, CI/CD, cryptography, and backup security.

For **taint-aware** detection (source → sink confirmation, fewer false positives),
add Semgrep as a second engine:

```yaml
# .github/workflows/security.yml in YOUR project
name: Security sweep
on: [pull_request]

permissions:
  contents: read

jobs:
  sweep-regex:
    # Portable regex scanner — no dependencies beyond bash + ripgrep/grep.
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Install ripgrep
        run: sudo apt-get update -qq && sudo apt-get install -y -qq ripgrep

      # Pin the scanner to a reviewed commit (supply-chain safety).
      - name: Fetch the scanner at a pinned commit
        run: |
          curl -fsSL -o scan.sh \
            https://raw.githubusercontent.com/TheLateNightArtisan/day-zero-security/<PINNED_COMMIT>/scripts/scan.sh
          chmod +x scan.sh

      - name: Detection sweep (regex)
        run: |
          ./scan.sh . > sweep-regex.txt || true
          cat sweep-regex.txt

      - uses: actions/upload-artifact@v4
        with:
          name: sweep-regex
          path: sweep-regex.txt
          retention-days: 14

  sweep-semgrep:
    # AST/taint-aware scanner — higher confidence, requires semgrep install.
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Install semgrep
        run: |
          pip install semgrep

      - name: Detection sweep (Semgrep taint rules)
        run: |
          bash scripts/scan-semgrep.sh . > sweep-semgrep.txt || true
          cat sweep-semgrep.txt

      - uses: actions/upload-artifact@v4
        with:
          name: sweep-semgrep
          path: sweep-semgrep.txt
          retention-days: 14

  selftest:
    # Keep this repo's own scanner honest on every PR.
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install ripgrep
        run: sudo apt-get update -qq && sudo apt-get install -y -qq ripgrep
      - name: Run scanner self-test
        run: ./scripts/selftest.sh
```

Replace `<PINNED_COMMIT>` with a commit SHA you have reviewed. To vendor the whole
skill instead — which also gives you the reference docs and Semgrep rules for triage:

```bash
git submodule add https://github.com/TheLateNightArtisan/day-zero-security.git .dzs
# then: bash .dzs/scripts/scan-all.sh . > sweep.txt || true
```

`scripts/scan-all.sh` runs both engines and merges output. If semgrep is not
installed, it falls back to the regex scanner alone.

To make CI **fail the build** on a specific pattern, parse the output:

```bash
./scripts/scan-all.sh . > sweep.txt || true
if grep -A50 '## Hardcoded secrets' sweep.txt | grep -qE '^[^ ]+:[0-9]+:'; then
  echo "::error::Hardcoded secrets detected. See the sweep log."
  exit 1
fi
```

### Secret scanning

Pair it with a real secret scanner — `scan.sh` is not one:

```yaml
- uses: gitleaks/gitleaks-action@v2
  env:
    GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```

### For this repository

This repo runs on every push and pull request:

| Job | What it enforces |
|---|---|
| **Lint shell scripts** | `bash -n` on every `.sh`; ShellCheck on `scripts/*.sh` |
| **Validate skill package** | Required files exist; `SKILL.md` frontmatter parses and has `name` / `description` / `license`; executable bits preserved |
| **Scanner self-test** | `./scripts/selftest.sh` passes on **both** engines (ripgrep and the `grep` fallback), including a regex-portability check — now **76 assertions** covering mobile, cloud, crypto, database, backup, WebSocket, and race-condition patterns |
| **Regex portability** | Every pattern compiles on both engines — lookaheads and non-capturing groups fail silently and would become permanent false negatives |
| **Doc/code sync** | `references/detection-patterns.md` and `scripts/scan.sh` still agree |
| **Secret scan** | gitleaks, with a narrow allowlist for the intentional-vuln fixtures |
| **Self-audit** | Runs `scan.sh` against this repo, uploads the report, comments on PRs |

---

## Adding the secure defaults to a new project

Mode B is most valuable at project init, before any feature code. Ask:

```
I'm starting a new <stack> project. Before we write feature code, set up the
security guardrails from the Day Zero Security skill: .gitignore that excludes
secrets, a .env.example with placeholder keys, pinned dependencies, and secret
scanning plus a SAST linter in CI. Then give me the per-endpoint checklist I'll
need to satisfy for each route.
```

You should get back:

- a `.gitignore` covering `.env`, `*.pem`, `*.key`, and credential files
- a `.env.example` with placeholder keys and no real values
- a commit hook or CI secret scanner from commit 1
- dependency pinning to exact known-good versions
- the per-endpoint checklist from `references/secure-by-design.md`

---

## Troubleshooting

**The agent doesn't mention security at all.**
The skill was not loaded. Skills-native agents decide relevance from the
`description` in the frontmatter — ask explicitly ("use the day-zero-security
skill"), or check the agent is reading the right directory. Rules-based agents:
confirm the adapter landed in the right path with valid frontmatter.

**The agent reports everything as a critical finding.**
It is pattern-matching instead of auditing. Push back:

> Those look like raw pattern hits. For each one, tell me the entry point, the
> sink, and whether the input is actually attacker-controlled. Reclassify
> anything you cannot prove as Suspected.

**The scanner returns 0 hits on a large codebase.**
Probably a search-scope problem, not a clean codebase. Run
`./scripts/scan.sh /path/to/app` on a known directory and confirm the target is
right. If you are on an old version, note that the ripgrep engine used to skip
hidden and gitignored files — `.env` and dotfile config were invisible to it.
That is fixed; run `./scripts/selftest.sh` to confirm your copy is current.

**`scan.sh: command not found` / permission denied.**

```bash
chmod +x scripts/scan.sh
bash scripts/scan.sh .   # or invoke it through bash
```

**The scanner flags `examples/vulnerable-app/`.**
Working as intended — those are intentional vulnerabilities. They are allowlisted
in `.gitleaks.toml` for the secret scanner only.

**gitleaks blocks a commit.**
If you added a file that looks like a credential, it is doing its job. Do not
widen the allowlist. Verify the value is fake, or restructure the example so the
literal is not a plausible secret.

**The skill's relative paths don't resolve.**
The skill resolves `references/` and `scripts/` against **its own directory**,
not your project root. Copy the whole skill directory rather than just
`SKILL.md`.

**Too many false positives.**
That is the most common complaint about scanners, and it is worth reporting.
Open an issue with the file, the line, the lead, and why it is benign. See
[CONTRIBUTING.md](../CONTRIBUTING.md#reporting-a-false-positive-in-this-skill).

---

## FAQ

**Does this replace a security professional?**
No. It raises the floor: it catches common classes early and consistently, and it
gives you a structured way to review code. It does not replace a threat model, a
penetration test, or someone accountable for the risk. The skill says this in its
own core principles, and it is why output is labelled Confirmed vs Suspected
rather than presented as authoritative.

**Is it safe to point at code I don't own?**
The scanner only reads files and never executes what it finds, so yes. Reporting
vulnerabilities you find is fine and encouraged — see
[SECURITY.md](../SECURITY.md) for how to disclose responsibly.

**Does it need network access?**
No. It is bash and markdown. It runs entirely offline.

**Which languages?**
The patterns are language-agnostic and cover the common web stack — PHP,
JavaScript/TypeScript, Python, Go, Java, Ruby, SQL, shell, and IaC. Per-language
sink lists are in `references/detection-patterns.md`. The methodology is not
language-bound.

**Is there a false-positive rate I should expect?**
Deliberately not zero. It is a lead generator, so it is tuned for recall over
precision. Every hit needs confirmation. If a category is unusably noisy for your
codebase, that is worth an issue.

**Can I use the scanner without the skill?**
Yes — `scripts/scan.sh` stands alone. You lose the methodology (how to confirm,
rank, and report), not the detection.

**How do I keep it current?**
Watch the repo and pull. `git pull` if you copied the directory; `git -C
<path> pull` if you symlinked it.

---

See also: [`SKILL.md`](../SKILL.md) (the skill itself) ·
[`CONTRIBUTING.md`](../CONTRIBUTING.md) ·
[`SECURITY.md`](../SECURITY.md) ·
[`examples/README.md`](../examples/README.md) ·
[`CHANGELOG.md`](../CHANGELOG.md)