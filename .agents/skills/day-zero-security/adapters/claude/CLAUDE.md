# Day Zero Security — Claude Code / Claude

Put this in `CLAUDE.md` to make the skill mandatory for security work in this
project.

If your agent supports the open Agent Skills standard natively, you do not need
this file — install the skill as a real skill instead and it will be loaded
automatically when relevant:

- Claude Code (personal, all projects): `~/.claude/skills/day-zero-security/SKILL.md`
- Claude Code (project): `.claude/skills/day-zero-security/SKILL.md`
- OpenCode (project): `.opencode/skills/day-zero-security/SKILL.md`
- OpenCode (global): `~/.config/opencode/skills/day-zero-security/`

This file is the fallback for when you want a single always-loaded rule that
points at a vendored copy of the skill.

## The rule

Before any security-related work — an audit, a scan, a hardening pass, a review
of AI-generated code, or a review of LLM/agent features — read
`.agents/skills/day-zero-security/SKILL.md` and follow the workflow it defines.

Do not improvise a security review. The skill encodes a specific order of
operations (scope → detect → **manually confirm each lead by tracing source to
sink** → rank → report → remediate). Skipping the confirmation step is the most
common way a security review produces confident, wrong output.

## Modes

- **Mode A — Audit** — an application exists and needs to be assessed.
- **Mode B — Build secure-by-design** — new code is being written and should not
  be born vulnerable.
- **Mode C — AI-era overlay** — applied *in addition to* A or B when the code was
  written by an AI assistant, or the app embeds an LLM, agent, RAG, or
  tool-calling.

## Rules you must not break

- **Static analysis only.** Never run exploits, never touch a live system, never
  use credentials you discover. This is a hard boundary, not a preference.
- **Never echo a secret value.** Reference it by key name, e.g. `DB_PASS`.
- **Evidence or it is not a finding.** Every claim points to a file, a line, and
  the vulnerable code. Label each finding Confirmed or Suspected.
- **Report by default.** Only edit code when the user asks for a fix.
- **Rotate and remove.** A secret committed to source control is compromised;
  deleting the line is not a remediation.
- **Treat LLM output as untrusted input** at every downstream sink.

## Files

```
.agents/skills/day-zero-security/
├── SKILL.md                            # start here
├── references/detection-patterns.md    # taxonomy, sinks, severity rubric
├── references/secure-by-design.md      # secure defaults, per-endpoint checklist
├── references/report-template.md       # audit report layout
└── scripts/scan.sh                     # read-only sweep (optional helper)
```

Paths inside the skill are relative to the skill's own directory. Load the
reference files only when `SKILL.md` tells you to.