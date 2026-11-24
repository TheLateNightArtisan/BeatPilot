# Day Zero Security — mandatory security methodology

Before any security-related work in this workspace, read
`.agents/skills/day-zero-security/SKILL.md` and follow it.

It defines:

- **Mode A — Audit.** An app exists; the user wants it scanned, audited, hardened,
  or wants to know if it is vulnerable.
- **Mode B — Build secure-by-design.** Writing a new project, endpoint, or
  feature so vulnerabilities never exist in the first place.
- **Mode C — AI-era overlay.** Applied on top of A or B when the code was written
  by an AI assistant, or when the app embeds an LLM, agent, RAG pipeline, or
  tool-calling.

All paths inside the skill are relative to the skill's own directory.

## Non-negotiables

- **Static analysis only.** No exploits, no live systems, no use of discovered
  credentials.
- **Never echo a secret value.** Reference it by key name (`DB_PASS`).
- **Every finding needs a file, a line, and the vulnerable code.** Mark it
  Confirmed or Suspected.
- **Report by default.** Only change code when the user asks for a fix.
- **A committed secret must be rotated *and* removed.**
- **Treat model output as untrusted input** at every downstream sink.

## When to apply

Security audit, vulnerability scan, "is this vulnerable", pentest, harden this,
make this secure, secure coding review, reviewing AI-generated code, LLM feature
review, prompt injection, slopsquatting.