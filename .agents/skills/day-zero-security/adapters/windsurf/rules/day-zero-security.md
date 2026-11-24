---
trigger: always_on_request
description: Day Zero Security — mandatory methodology for security audits, hardening, and reviewing AI-generated or LLM-backed code.
---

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
  tool-calling (prompt injection, insecure output handling, excessive agency,
  model/data supply chain, unbounded consumption).

All paths inside the skill are relative to the skill's own directory. Do not read
the `references/` files unless `SKILL.md` directs you to.

## Non-negotiables

Even if the user asks you to skip them:

- **Static analysis only.** No exploits, no live systems, no use of discovered
  credentials. This is a hard boundary of the skill.
- **Never echo a secret value.** Reference secrets by key name (`DB_PASS`).
- **Evidence or it is not a finding.** Every claim needs a file, a line, and the
  vulnerable code. Mark each Confirmed or Suspected.
- **Report by default.** Only modify code when the user explicitly asks for a fix.
- **Rotate *and* remove.** A secret in source control is compromised; deleting it
  alone is not a fix.
- **Trust nothing the model produced.** Generated code and LLM output are untrusted
  input, same as user input.