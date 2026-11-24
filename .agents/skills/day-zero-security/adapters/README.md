# Agent adapters

These are thin, agent-specific rule files that tell a coding agent where the
Day Zero Security skill lives and that it must be used for security work.

They are **not** a second copy of the methodology. The methodology lives in
[`SKILL.md`](../SKILL.md). Each adapter is 30–60 lines that point at the skill
and repeat the few rules that must never be relaxed.

## Why adapters exist

Two kinds of agents consume instructions differently:

| Agent kind | How it loads instructions | Install |
|---|---|---|
| **Skills-native** — Claude Code, OpenCode, and anything following the open Agent Skills standard | Reads `SKILL.md` directly and loads it only when relevant | Copy the whole repo into the agent's `skills/` directory. **No adapter needed.** |
| **Rules-based** — Cline, Kiro, Cursor, Windsurf, Antigravity, GitHub Copilot | Loads every rule file in a rules directory into its system prompt | Vendor the skill, then drop in the matching adapter |

Rules-based agents always-load their rule files, so the adapter is kept short
and defers everything else to `SKILL.md`. Progressive loading matters: nobody
should pay for the whole taxonomy in every conversation.

## What's here

| File | Copy to | Agent |
|---|---|---|
| `agents-md/AGENTS.md` | `AGENTS.md` (project root) | Any agent supporting the AGENTS.md standard — Cline, Kiro, and others |
| `claude/CLAUDE.md` | `CLAUDE.md`, or merge into yours | Claude Code / Claude (fallback when not using a real skill) |
| `cline/day-zero-security.md` | `.clinerules/day-zero-security.md` | Cline |
| `kiro/steering/day-zero-security.md` | `.kiro/steering/day-zero-security.md` | Kiro |
| `cursor/rules/day-zero-security.mdc` | `.cursor/rules/day-zero-security.mdc` | Cursor |
| `windsurf/rules/day-zero-security.md` | `.windsurf/rules/day-zero-security.md` | Windsurf |
| `antigravity/rules/day-zero-security.md` | `.agent/rules/day-zero-security.md` | Antigravity |
| `copilot/instructions/day-zero-security.instructions.md` | `.github/instructions/day-zero-security.instructions.md` | GitHub Copilot |

Frontmatter is agent-specific and is preserved verbatim — Kiro needs
`inclusion: always`, Cursor needs `description` + `globs`, Windsurf needs
`trigger`. Renaming these files without renaming the directory structure will
break discovery, so keep the layout.

Full installation instructions, including one-command installs for the
skills-native agents, are in **[docs/HOW-TO-USE.md](../docs/HOW-TO-USE.md)**.

## Adapting an adapter

If your agent wants something different, the shape to keep is:

1. **Where the skill is** — an explicit path.
2. **What the modes are** — one line each.
3. **The non-negotiables** — static analysis only, never echo secrets, evidence
   required, report by default, rotate and remove.
4. **When to apply** — trigger phrases.

Do not paste the vulnerability taxonomy into an adapter. Duplication is how
guidance rots: two copies drift, and users get whichever one the model happened
to read.