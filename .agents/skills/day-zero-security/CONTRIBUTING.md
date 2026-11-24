# Contributing to Day Zero Security

Thanks for helping make AI-assisted software safer. This project is a **skill**
(a `SKILL.md` instruction set plus references and a scanner), so contributions
usually look like documentation or detection patterns rather than application
code.

By participating you agree to the [Code of Conduct](CODE_OF_CONDUCT.md).

## Where to put things

| You want to change… | Edit |
|---|---|
| The audit / build workflow itself | `SKILL.md` |
| The vulnerability taxonomy or detection rules | `references/detection-patterns.md` **and** `scripts/scan.sh` |
| Secure-coding defaults or snippets | `references/secure-by-design.md` |
| The audit report layout | `references/report-template.md` |
| Installation / usage instructions | `docs/HOW-TO-USE.md`, `README.md` |

`scripts/scan.sh` and `references/detection-patterns.md` are deliberately kept in
sync. A pattern that exists in one and not the other is a bug, and CI enforces a
floor on both counts.

## Contributor quick start

```bash
git clone https://github.com/TheLateNightArtisan/day-zero-security.git
cd day-zero-security

# Everything below must pass before you open a PR.
./scripts/selftest.sh     # proves the scanner still detects the known fixtures
shellcheck scripts/*.sh   # if you have shellcheck installed
./scripts/scan.sh .       # dogfood: audit your own diff
DZS_VALIDATE=1 ./scripts/scan.sh .   # every regex is portable
```

If you have Docker, you can run shellcheck without installing it:

```bash
docker run --rm -v "$PWD:/mnt" koalaman/shellcheck:stable scripts/*.sh
```

## Regex portability — read this before adding a pattern

`scan.sh` must run on **ripgrep** (Rust regex) *and* `grep -E` (POSIX ERE). The
danger is that the unsupported constructs fail **silently**: `grep -E` prints a
warning to stderr and then simply never matches. A lookahead typo therefore becomes
a permanent false negative with a green build.

**Never use:** lookaheads `(?=` / `(?!`, lookbehinds `(?<=` / `(?<!`,
non-capturing groups `(?:…)`, named groups `(?<name>…)`, inline flags `(?i)`,
backreferences `\1`, or atomic groups `(?>…)`. None of these are POSIX ERE, and
ripgrep's default engine does not support them either without `--pcre2`.

**Avoid:** multibyte characters inside character classes, which are locale-dependent.

`./scripts/selftest.sh` runs `DZS_VALIDATE=1`, which compiles every pattern against
the live engine and fails the build on any complaint. If it passes locally it will
pass in CI — and if it fails, the fix is to rewrite the pattern portably, never to
weaken the check.

## Adding a new detection pattern

1. **Pick a real bug class.** Add it to the taxonomy in
   `references/detection-patterns.md` with: CWE ID, affected languages, the sink
   list, and — critically — **what distinguishes a true positive from a false
   positive**.
2. **Add the pattern to `scripts/scan.sh`.** Reuse the existing
   `section "<title> (CWE-xxx)" '<regex>' ...` form. Patterns must work in both
   ripgrep (Rust regex) and `grep -E`. Avoid backreferences and lookarounds —
   neither engine supports them portably.
3. **Add a fixture.** Put an intentionally vulnerable snippet under
   `examples/` and assert it in `scripts/selftest.sh`. A pattern with no
   regression test will silently rot.
4. **Run `./scripts/selftest.sh`.** Both the ripgrep and grep paths are exercised
   in CI; locally you can force the fallback with `DZS_FORCE_GREP=1`.
5. **Document the false-positive profile** so users can triage hits without
   guessing.

## Adding an AI/LLM-era detection

LLM findings are mapped to the **OWASP Top 10 for LLM Applications**
(LLM01 Prompt Injection, LLM02 Insecure Output Handling, LLM06 Excessive
Agency, etc.) in addition to the usual CWE mapping. When you add one, state
which LLM ID it maps to and which CWE, if any.

Keep these as **leads**. Static pattern matching cannot see data flow, so an
LLM-pattern hit is only a candidate. Say so in the docs.

## Style

- Markdown: one sentence per idea, no marketing tone. Prefer a concrete example
  over an adjective.
- Keep lines readable in a terminal (~100 columns).
- British vs American spelling: either is fine, but stay consistent within a
  file.
- Scripts: POSIX-friendly bash, `set -uo pipefail`, quote every expansion,
  never `eval`, never execute anything discovered inside the target tree.

## Safety rules for this repository

- **Never** run exploits, or add anything that touches a live system.
- **Never** commit a real credential. `examples/` may contain fake ones; the
  allowlist in `.gitleaks.toml` is scoped to those files only.
- **Never** "fix" the code under `examples/vulnerable-app/`. It is the test
  corpus. If you think a fixture should change, open an issue first and explain
  the tradeoff.
- If you discover a vulnerability in **someone else's** software, report it to
  that project privately first. See [SECURITY.md](SECURITY.md).

## Pull requests

1. Branch from `master`: `git checkout -b fix/false-positive-on-otp-regex`.
2. Keep the diff focused — one concern per PR.
3. Fill in the PR template, especially the "How was this verified?" section.
4. CI must be green. The self-test is the gate; do not weaken it to make a PR
   pass.
5. Use a conventional-ish subject: `fix:`, `feat:`, `docs:`, `test:`, `ci:`.

## Reporting a false positive in this skill

Open an issue with the **file, the line, the lead you got, and why it is
benign**. False positives are the main reason people abandon a scanner, so these
reports are as valuable as missing-detection reports.

## License

By contributing you agree that your work is licensed under the
[MIT License](LICENSE).