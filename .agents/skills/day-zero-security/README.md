<h1 align="center">Day Zero Security</h1>

<p align="center">
  <strong>A security skill for AI coding agents.</strong><br>
  Audit existing apps. Build secure ones from the first commit.<br>
  Catch what AI-generated code systematically gets wrong.
</p>

<p align="center">
  <a href="docs/HOW-TO-USE.md"><strong>📖 How to use</strong></a> ·
  <a href="SKILL.md"><strong>🧠 The skill</strong></a> ·
  <a href="examples/"><strong>🧪 Vulnerable example</strong></a> ·
  <a href="CONTRIBUTING.md"><strong>🤝 Contributing</strong></a>
</p>

<p align="center">
  <a href="https://github.com/TheLateNightArtisan/day-zero-security/actions/workflows/security.yml">
    <img src="https://github.com/TheLateNightArtisan/day-zero-security/actions/workflows/security.yml/badge.svg" alt="CI">
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT">
  </a>
  <img src="https://img.shields.io/badge/agents-any%20agent-lightgrey.svg" alt="Works with any agent">
  <img src="https://img.shields.io/badge/dependencies-none-lightgrey.svg" alt="No dependencies">
</p>

---

## The problem

AI coding agents write code that looks correct. The happy path works. The tests
pass. And the security properties are quietly wrong in the specific ways models
get wrong every time:

- an authorization check that looks real but gates nothing
- error branches and validation that were never in the prompt
- a dependency name the model invented
- a default admin password in generated config
- LLM output pasted into `innerHTML` without a thought

Day Zero Security gives your agent an explicit, repeatable method for catching
these — and for not shipping them in the first place.

## What it is

An [Agent Skills](https://agentskills.io)-compatible skill: a `SKILL.md` file an
agent loads **only when it's relevant**, plus reference material it pulls in on
demand and one read-only shell scanner.

- **Tool-agnostic.** Works with Claude Code, OpenCode, Cursor, Cline, Kiro,
  Windsurf, Antigravity, GitHub Copilot, and any LLM you can paste a prompt into.
- **Model-agnostic.** Nothing depends on a particular model's behaviour.
- **Zero dependencies.** Bash and markdown. No install step, no package manager,
  no network. There is no `package.json` by design.
- **Language-agnostic.** PHP, JS/TS, Python, Go, Java, Ruby, SQL, shell, and IaC.

## The three modes

| Mode | When | Goal |
|---|---|---|
| **A — Audit** | An app already exists. "Audit this", "is this vulnerable?", "harden this" | Find real vulnerabilities, prove them with code evidence, rank by severity, give fixes and a verification step. |
| **B — Build secure-by-design** | Starting a new project, feature, or endpoint | Prevent the vulnerability from existing, via 14 non-negotiable defaults. |
| **C — AI-era overlay** | *(not a separate mode — applied on top of A or B)* | The code was written by an AI assistant, or the app embeds an LLM, agent, RAG, or tool-calling. |

If both apply — "audit this, then help me build v2 securely" — run A first and
carry the findings into B.

### Mode C in one line

It covers two distinct problems: the **code** was AI-generated (systematic,
predictable gaps), or the **app** uses an LLM (prompt injection, insecure output
handling, excessive agency, supply chain, unbounded consumption — mapped to the
[OWASP Top 10 for LLM Applications](https://owasp.org/www-project-top-10-for-large-language-model-applications/)).

## Quick start

```bash
git clone https://github.com/TheLateNightArtisan/day-zero-security.git
cd day-zero-security

# Prove the scanner works against the intentional fixture
./scripts/selftest.sh

# Scan any codebase
./scripts/scan.sh /path/to/your/app
```

Then install it in your agent — one command, per agent, in
**[docs/HOW-TO-USE.md](docs/HOW-TO-USE.md)**:

```bash
# Claude Code — personal, all projects
mkdir -p ~/.claude/skills && cp -r day-zero-security ~/.claude/skills/day-zero-security

# OpenCode — project
mkdir -p .opencode/skills && cp -r day-zero-security .opencode/skills/day-zero-security
```

And ask it something:

```
Audit this application for security vulnerabilities. Confirm each lead by tracing
source to sink and give me file and line evidence. Mark everything Confirmed or
Suspected, and don't change code yet.
```

## What makes it different

**It refuses to confuse a pattern match with a vulnerability.** The scanner emits
*leads*; the skill's job is to confirm each one by tracing input to sink before
calling it a finding. That step is the whole point, and it's the step most
tooling skips.

**Every finding is graded.** Confirmed or Suspected, severity from a stated
rubric, mapped to CWE and OWASP Top 10 — and LLM findings mapped to the OWASP
LLM Top 10 as well, so both lenses stay traceable.

**It says "suspected" out loud.** Generated access-control code is treated as
unproven until execution-path tracing proves otherwise. Comments don't count;
they're generated too.

**It can't cause harm.** `scan.sh` reads files. It never writes, never executes
what it finds, never follows a discovered credential or URL. Point it at code you
don't trust.

**It's tested.** `scripts/selftest.sh` asserts the scanner still detects the known
fixture vulnerabilities, on both the ripgrep and grep paths. If someone loosens a
regex, CI fails instead of the scanner silently becoming a no-op.

## Project layout

```
day-zero-security/
├── SKILL.md                          # the skill — modes, workflows, principles
├── docs/HOW-TO-USE.md                # per-agent install + prompt cookbook
├── references/
│   ├── detection-patterns.md         # taxonomy, sinks, severity rubric, CWE/OWASP maps
│   ├── secure-by-design.md           # secure defaults + per-endpoint checklist
│   └── report-template.md            # audit report layout
├── scripts/
│   ├── scan.sh                       # read-only detection sweep (23 sections)
│   ├── scan-history.sh               # secret sweep across git history
│   └── selftest.sh                   # regression test for the scanner
├── adapters/                         # rules files for non-skills-native agents
├── examples/                         # intentionally vulnerable app + generator
├── .github/workflows/security.yml    # CI: lint, validate, self-test, secret scan
└── .gitleaks.toml                    # narrow allowlist for the vulnerable fixtures
```

## The scanner

`scripts/scan.sh` stands alone — you don't need an agent to use it.

```bash
./scripts/scan.sh                    # current directory
./scripts/scan.sh /path/to/app       # specific target
./scripts/scan.sh . | grep '^## '    # hit counts only, for triage
DZS_FORCE_GREP=1 ./scripts/scan.sh . # force the grep fallback
DZS_VALIDATE=1 ./scripts/scan.sh .   # check every regex is portable
```

It sweeps **23 sections** covering the full OWASP Top 10 plus the AI-era classes:

SQL injection · hardcoded secrets · auth bypass · XSS · SSRF (including cloud-metadata
reachability) · insecure TLS · weak randomness · weak crypto · permissive CORS ·
command injection · error disclosure · broken access control · over-broad IaC and
container escape · LLM/agent sinks · **CI/CD pipelines** · **JWT validation** ·
**mass assignment** · **prototype pollution** · **XXE** · **server-side template
injection** · **GraphQL** · **ReDoS** · **agent-runtime instruction poisoning and
MCP supply chain**.

A second script covers what no tree scan can reach:

```bash
./scripts/scan-history.sh            # secrets in git history, values redacted
```

A secret deleted from the working tree is still in every clone, every fork, and the
remote — so rotation, not deletion, is the remediation.

It is a **lead generator, not a vulnerability scanner.** It cannot see data flow,
so it cannot tell whether input reaching a sink is attacker-controlled. Treat
the output as a worklist.

## Compatible agents

| Agent | Install | Guide |
|---|---|---|
| Claude Code / Claude | `.claude/skills/` or `~/.claude/skills/` | [guide](docs/HOW-TO-USE.md#method-1--skills-native-agents-recommended) |
| OpenCode | `.opencode/skills/` or `~/.config/opencode/skills/` | [guide](docs/HOW-TO-USE.md#method-1--skills-native-agents-recommended) |
| Cline | `.clinerules/` | [guide](docs/HOW-TO-USE.md#method-2--rules-based-agents) |
| Kiro | `.kiro/steering/` | [guide](docs/HOW-TO-USE.md#method-2--rules-based-agents) |
| Cursor | `.cursor/rules/` | [guide](docs/HOW-TO-USE.md#method-2--rules-based-agents) |
| Windsurf | `.windsurf/rules/` | [guide](docs/HOW-TO-USE.md#method-2--rules-based-agents) |
| Antigravity | `.agent/rules/` | [guide](docs/HOW-TO-USE.md#method-2--rules-based-agents) |
| GitHub Copilot | `.github/instructions/` | [guide](docs/HOW-TO-USE.md#method-2--rules-based-agents) |
| Anything else | Paste `SKILL.md` into your system prompt | [guide](docs/HOW-TO-USE.md#method-3--no-install-at-all) |

Ready-made adapters are in [`adapters/`](adapters/README.md).

## Contributing

New detection patterns are the most valuable contribution. Each needs a CWE, a
false-positive profile, a fixture, and an assertion in `scripts/selftest.sh`.

```bash
./scripts/selftest.sh          # must pass
./scripts/scan.sh .            # dogfood your own diff
```

See [CONTRIBUTING.md](CONTRIBUTING.md). Found a false positive? That's as useful
as a missing detection — [tell us](CONTRIBUTING.md#reporting-a-false-positive-in-this-skill).

## Security

Report vulnerabilities in this repository **privately** via
[Security Advisories](SECURITY.md). Note that `examples/vulnerable-app/` is
deliberately insecure and is allowlisted in `.gitleaks.toml` — a scanner flagging
it is working, not broken.

## License

[MIT](LICENSE) © Day Zero Security