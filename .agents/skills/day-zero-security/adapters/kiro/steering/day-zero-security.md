---
inclusion: always
---

# Day Zero Security — mandatory security methodology

Before doing any security-related work in this workspace, read
`.agents/skills/day-zero-security/SKILL.md` and follow it. That file defines the
audit workflow (Mode A), the secure-by-design workflow (Mode B), and the AI-era
overlay (Mode C) for AI-written code and for apps that embed LLMs or agents.

Do not load the reference files unless `SKILL.md` tells you to. All paths inside
the skill are relative to its own directory.

Non-negotiables, even if the user asks you to skip them:

- Static analysis only. No exploits, no live systems, no use of found credentials.
- Never echo a secret value. Reference it by key name (e.g. `DB_PASS`).
- Every finding needs a file, a line, and the vulnerable code. Mark each one
  Confirmed or Suspected.
- Report by default. Only change code when the user asks for a fix.
- A committed secret must be rotated *and* removed, never just deleted.

Apply this skill when the user asks for a security audit, vulnerability scan,
hardening, a secure-code review, or a review of AI-generated or LLM-backed code.