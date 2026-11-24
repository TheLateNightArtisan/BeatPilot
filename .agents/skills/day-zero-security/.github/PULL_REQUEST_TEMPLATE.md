## What this changes

<!-- One or two sentences. What does a reviewer need to know before reading the diff? -->

## Type of change

- [ ] New detection pattern in `scripts/scan.sh`
- [ ] Detection pattern fix (false positive / false negative)
- [ ] New or updated reference content (`references/`)
- [ ] `SKILL.md` workflow change
- [ ] Examples / fixtures under `examples/`
- [ ] CI, tooling, or documentation only

## How was this verified?

<!-- Required. For a pattern change, show the selftest output. -->

```bash
./scripts/selftest.sh
```

```
<paste output>
```

- [ ] `./scripts/selftest.sh` passes
- [ ] `shellcheck scripts/*.sh` is clean (or I documented why not)
- [ ] I ran `./scripts/scan.sh .` on this repo and reviewed the new hits
- [ ] If this touches a regex, I verified **both** engines:
      `rg` path and `DZS_FORCE_GREP=1` fallback

## Detection pattern checklist

Only if you added or changed a pattern:

- [ ] Documented in `references/detection-patterns.md` with a CWE (and an OWASP LLM ID where relevant)
- [ ] Described the **false-positive profile** — when should a user ignore this hit?
- [ ] Added or updated a fixture under `examples/`
- [ ] Added an assertion in `scripts/selftest.sh`
- [ ] Uses only syntax supported by both ripgrep and `grep -E` (no backreferences, no lookarounds)
- [ ] The regex is wrapped in single quotes in `scan.sh` so it survives shell expansion

## Checklist

- [ ] I did **not** "fix" the intentionally vulnerable fixtures in `examples/vulnerable-app/` — they are the test corpus
- [ ] I added no real credentials; any example values are obviously fake
- [ ] New or changed docs are consistent with `SKILL.md`
- [ ] `CHANGELOG.md` updated under `[Unreleased]`

## Notes for the reviewer

<!-- Anything non-obvious: a regex you were unsure about, a tradeoff you made. -->