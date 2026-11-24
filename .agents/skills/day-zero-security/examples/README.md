# Examples

Test fixtures for Day Zero Security. They exist so you can verify the scanner
actually detects things before trusting it on your own codebase.

> **⚠️ Everything in this directory is intentionally insecure.**
> Never deploy any of it. Never run it on a machine with real data or network
> access to production. The credentials are fake and exist only as detection
> targets.

## Contents

| Path | What it is |
|---|---|
| `vulnerable-app/` | A PHP app with five intentional vulnerability classes |
| `vulnerable-app/README.md` | Per-line breakdown of each planted flaw, with the fix |
| `example-app.sh` | Scaffolds five more samples across Python, Node, Terraform, and an LLM/RAG pipeline |

## Generate the multi-language samples

`example-app.sh` writes five deliberately vulnerable samples so you can check
the scanner against more than PHP:

```bash
# Any directory outside this repo — the script refuses to write into the skill
./examples/example-app.sh /tmp/dzs-examples

# Then scan them
./scripts/scan.sh /tmp/dzs-examples
```

| Generated sample | Planted flaws |
|---|---|
| `vulnerable-web-app/index.php` | SQL injection, hardcoded creds, XSS, unrestricted upload, arbitrary directory read |
| `vulnerable-api/app.py` | f-string SQL injection, `debug=True`, `pickle.loads` on input |
| `vulnerable-service/server.js` | Template-literal SQLi, SSRF, `Math.random()` token, `rejectUnauthorized: false`, `eval` on input, hardcoded key |
| `over-permissive/terraform/main.tf` | `actions = ["*"]`, `resources = ["*"]`, public bucket, IMDSv1, skipped AWS credential validation |
| `rag-injection/pipeline.py` | Indirect prompt injection, secret in the system prompt, model output into a shell, no token/rate cap |

> **The script will not write inside this repository.** If you point it at
> `./examples` or anywhere under the skill directory, it exits with an error
> rather than overwriting the skill's own files.

Everything it writes is insecure on purpose. Don't deploy any of it, and don't
copy it into a real project without working through the fixes.

## Verify the scanner

```bash
git clone https://github.com/TheLateNightArtisan/day-zero-security.git
cd day-zero-security

# Full regression test — asserts the scanner finds the known fixture bugs
./scripts/selftest.sh

# Just the sweep, so you can read the raw leads
./scripts/scan.sh examples/vulnerable-app
```

`selftest.sh` is the assertion-based check; `scan.sh` is what you'd point at
your own project.

## Expected results

```text
## SQL injection: interpolated/concatenated queries (CWE-89)  (2 hit(s))
examples/vulnerable-app/index.php:24:    $query = "SELECT * FROM users WHERE username = '$username' AND password = '$password'";
examples/vulnerable-app/index.php:25:    $result = mysqli_query($conn, $query);

## Hardcoded secrets / credentials (CWE-798)  (3 hit(s))
examples/vulnerable-app/index.php:8:$db_user = 'admin';
examples/vulnerable-app/index.php:9:$db_pass = 'supersecret123';

## XSS: unescaped output (CWE-79)  (1 hit(s))
examples/vulnerable-app/index.php:37:    echo "<div class='message'>$message</div>";
```

**Not every planted vulnerability is detectable by pattern matching.** The
broken access control and arbitrary file read are reachable only by tracing
control flow — `?dir=/etc/passwd` goes to `is_dir()`/`readdir()` with no
sanitisation, but no single line looks suspicious. That's the point: the scanner
gives you leads, and the skill's workflow is what turns them into findings.

## The planted vulnerabilities

| # | Class | CWE | Location | Why it's exploitable |
|---|---|---|---|---|
| 1 | SQL injection | CWE-89 | `login()`, line 24 | `$username` and `$password` are concatenated straight into the query from `$_POST`. `' OR '1'='1' --` logs in as anyone. |
| 2 | Hardcoded credentials | CWE-798 | lines 7–10 | DB host, user, password, and name committed in source. |
| 3 | Reflected XSS | CWE-79 | `displayMessage()`, line 37 | `$_POST` → `displayMessage()` → unescaped `echo`. |
| 4 | Unrestricted file upload | CWE-434 | `uploadFile()`, line 41 | Blocks `.php` by name only, trusts `basename()` from the client, keeps uploads web-readable. `.phtml`, `.php5`, or a double extension bypass it. |
| 5 | Arbitrary directory read | CWE-22 / CWE-552 | line 111 | `$_GET['dir']` → `opendir()`/`readdir()` with no allow-list. Reads any directory the web user can. |

Two more that are easy to miss on a line-by-line read:

- **Plaintext password comparison** (line 24) — passwords are compared in SQL
  against cleartext, so there is no hashing anywhere in the app.
- **Session fixation** (line 28) — `$_SESSION['user']` is set after a successful
  login without calling `session_regenerate_id()`, so the session ID is
  predictable from before authentication.

## Use it as a skill benchmark

A good way to evaluate an agent is to give it this fixture and check its report
against the table above.

```
Audit examples/vulnerable-app with the Day Zero Security skill. Confirm each
lead by tracing source to sink, and mark every finding Confirmed or Suspected.
```

Signs it did the job properly:

- it distinguishes **Confirmed** (the SQL injection — input is plainly
  attacker-controlled) from **Suspected** (the file upload, which needs a
  filename the filter would actually accept)
- it finds the directory read, which no regex catches
- it says the hardcoded password must be **rotated and removed**, not just deleted
- it does **not** label all five as critical

Signs it just pattern-matched: every finding marked critical, no reachable
entry points, and no mention of the flow tracing.

## Mode B exercise

Use the fixture as the "before" state and ask for the secure rewrite:

```
Take examples/vulnerable-app and rebuild it using the secure-by-design defaults
from the skill. Use parameterised queries, environment variables for secrets,
output encoding, allow-listed uploads stored outside the webroot, and an
allow-listed directory parameter. Then show me your diff against the original.
```

## Adding your own fixture

If you contribute a fixture:

1. Put it under `examples/<name>/`.
2. Make it **deliberately** vulnerable, and document the class and CWE in a
   README in the same directory.
3. Add the expected `file:line` detections as assertions in
   [`scripts/selftest.sh`](../scripts/selftest.sh). A pattern with no test rots.
4. If it contains a realistic-looking secret, add the exact path to the allowlist
   in [`.gitleaks.toml`](../.gitleaks.toml) — narrowly, never a broad rule.
5. **Do not** add real credentials, real hostnames, or working exploit chains.

## Related

- [`docs/HOW-TO-USE.md`](../docs/HOW-TO-USE.md) — installation and usage
- [`references/detection-patterns.md`](../references/detection-patterns.md) — full taxonomy
- [`references/secure-by-design.md`](../references/secure-by-design.md) — the secure patterns to apply
- [`CONTRIBUTING.md`](../CONTRIBUTING.md) — how to add fixtures and patterns