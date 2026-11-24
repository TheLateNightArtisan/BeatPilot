# Security Policy

## Reporting a vulnerability in this repository

If you find a security problem in **Day Zero Security itself** — for example a
command-injection flaw in `scripts/scan.sh`, a detection rule that leaks secret
values into its output, or documentation that teaches an insecure pattern —

1. **Open a [private security advisory](https://github.com/TheLateNightArtisan/day-zero-security/security/advisories/new)**
   (Security → Report a vulnerability). Do not open a public issue.
2. Include: affected file/line, reproduction steps, impact, and your suggested fix.
3. You should get an acknowledgement within 72 hours and a status update within
   7 days.

Please do not run automated scanners against this repository at scale, and do not
include real credentials in a report — describe the shape instead.

### What counts as in scope

| In scope | Out of scope |
|---|---|
| Injection in `scripts/scan.sh` or `scripts/selftest.sh` | Missing detection rules (that's a feature request — use the issue tracker) |
| Secret values printed by the scanner (it must redact) | Findings in `examples/vulnerable-app/` — those are intentional |
| Docs instructing an insecure practice | Weaknesses in third-party dependencies (report upstream) |
| A bypass that makes the scanner silently scan nothing | Generic "this tool could use AI" suggestions |

### Intentional findings

`examples/vulnerable-app/` and `examples/example-app.sh` are **deliberately
insecure**. They exist so users can verify the scanner works. A finding there is
not a vulnerability in this project, and it is allowlisted in
`.gitleaks.toml`. If a scanner flags them, that is the scanner working.

## Reporting a vulnerability in *someone else's* software

This skill audits other people's code. Be a good citizen about it:

- Report privately to the owning project **first**, with a reasonable
  disclosure window (commonly 90 days).
- Never test against systems you do not own or have written permission to test.
- Never exfiltrate data. Stop at proof of concept.
- Never use discovered credentials. Note their existence, report them, and let
  the owner rotate them.
- The skill's own rules — static analysis, read-only, no live exploitation —
  apply to your testing too. See `SKILL.md` § Core principles.

## Trust model for this repository

### `scripts/scan.sh` is read-only by contract

The scanner opens files and greps them. It must never:

- execute, source, or import anything it finds in the target tree,
- write to, move, or delete files in the target tree,
- follow a discovered credential or URL out to the network.

If you add a feature, keep that contract. Run it against untrusted code.

### Targets are untrusted input

Point the scanner at repositories you may not fully trust. It is designed for
that, but note that it reads every file it can, so avoid pointing it at
directories containing data you must not expose to the tool's owner or CI logs.

### The scanner's output is sensitive

Lead output can contain fragments of the secrets it detects. When you paste
`scan.sh` output into an issue, a chat, or a CI artifact:

- **Redact secret values.** Reference them by key name (`DB_PASS`), not value.
- Treat the raw output as confidential if the target repo has a private security
  program.
- The GitHub Actions self-audit job uploads a report as an artifact with a 14-day
  retention. On a public repository, treat that artifact as public.

## Supported versions

This project has no released versions or long-term support branches. Security
fixes land on `master`. If you need stability, pin a commit SHA.

## Security-relevant defaults we hold ourselves to

- Dependencies in this repo are shell scripts only — there is no package
  manifest to compromise. We intend to keep it that way.
- The CI workflow pins its actions to major version tags and runs with
  read-only `contents` permission by default.
- Any PR that loosens a detection pattern or weakens the self-test will be
  challenged in review. If you think a rule needs relaxing, open an issue with
  the false-positive evidence.