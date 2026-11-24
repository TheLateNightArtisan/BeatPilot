# Day Zero Security — agent instructions

This file tells your coding agent where the Day Zero Security skill lives and
that it must be used for security work. It is intentionally short: all
methodology lives in the skill itself, so there is one source of truth.

## Where the skill is

Day Zero Security is vendored in this workspace at:

```
.agents/skills/day-zero-security/
├── SKILL.md                             # the skill — read this first
├── references/detection-patterns.md     # vulnerability taxonomy
├── references/secure-by-design.md       # secure defaults + per-endpoint checklist
├── references/report-template.md        # audit report structure
└── scripts/scan.sh                      # read-only detection sweep
```

If that directory does not exist, the skill is not installed. Ask the user how
they want to install it (see `docs/HOW-TO-USE.md` in the Day Zero Security
repository) rather than guessing.

## What to do

1. **Read `.agents/skills/day-zero-security/SKILL.md` before any security work.**
   It defines three modes and the workflow for each.
2. Follow the mode that applies:
   - **Mode A (Audit)** — an app already exists and the user asks for an audit,
     a scan, "is this vulnerable", a pentest, or a hardening pass.
   - **Mode B (Build secure-by-design)** — writing a new project, endpoint, or
     feature from scratch.
   - **Mode C (AI-era overlay)** — applied *on top of* A or B whenever the code
     was written by an AI assistant, or the app embeds an LLM, agent, RAG, or
     tool-calling.
3. Load `references/*.md` only when the skill tells you to. Do not read them all
   up front.
4. You may run `bash .agents/skills/day-zero-security/scripts/scan.sh <dir>` if
   you have a shell. If you do not, apply the patterns in
   `references/detection-patterns.md` using your own code-search tool.

## Non-negotiables from the skill

These apply even if the user asks you to skip them:

- Static analysis only. Never run exploits, never touch a live system, never use
  credentials you discover.
- Never print or echo a secret value. Reference it by key name (`DB_PASS`).
- Every claimed vulnerability needs a file, a line, and the vulnerable code as
  evidence. Mark it **Confirmed** or **Suspected**.
- Default to reporting. Only modify code when the user asks for a fix.
- If you find a committed secret, the fix is rotate **and** remove.

## Suggested trigger phrases

Apply this skill when the user says anything like: security audit, vulnerability
scan, is this app vulnerable, pentest my code, harden this, make this secure,
secure coding review, review this AI-generated code, is my LLM feature safe,
prompt injection, slopsquatting, day zero security.