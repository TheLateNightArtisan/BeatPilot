# ⚠️ Intentionally Vulnerable Application

**This application is insecure on purpose.** It exists as a test fixture for the
Day Zero Security scanner. Do not deploy it. Do not run it on a host with real
data or network access to production. Do not use it as a starting point for a
real project without reading the fixes below.

The credentials in here are fake. They are committed so the scanner has
something realistic to detect.

## Vulnerabilities

### 1. SQL injection — CWE-89

```php
// index.php:18-25
function login($username, $password) {
    $query = "SELECT * FROM users WHERE username = '$username' AND password = '$password'";
    $result = mysqli_query($conn, $query);
```

`$username` and `$password` come from `$_POST` via `getInput()` and are
concatenated into the query with no parameterisation and no escaping.

- `' OR '1'='1' -- ` as the username authenticates as the first user in the table.
- `' UNION SELECT ... --` extracts arbitrary data.
- The table structure is guessed from error messages, which the app will happily
  surface if `display_errors` is on.

**Fix:** prepared statements with bound parameters.

```php
$stmt = $conn->prepare('SELECT id, username FROM users WHERE username = ?');
$stmt->bind_param('s', $username);
$stmt->execute();
```

### 2. Hardcoded credentials — CWE-798

```php
// index.php:7-10
$db_host = 'localhost';
$db_user = 'admin';
$db_pass = 'supersecret123';
$db_name = 'vulnerable_db';
```

Real credentials committed to source control are compromised the moment they
are pushed — the fix is **rotate and remove**, never just remove.

**Fix:** environment variables, with a `.env.example` holding only placeholder
keys, and `.env` gitignored from the first commit.

### 3. Reflected XSS — CWE-79

```php
// index.php:36-38
function displayMessage($message) {
    echo "<div class='message'>$message</div>";
}
```

`displayMessage("Welcome, $username!")` passes unescaped `$_POST` input straight
into HTML. A payload in the username field executes in the victim's browser.

**Fix:** escape on output for the HTML context — `htmlspecialchars($message,
ENT_QUOTES, 'UTF-8')`, or a template engine that auto-escapes.

### 4. Unrestricted file upload — CWE-434

```php
// index.php:41-62
$target_file = $target_dir . basename($file["name"]);
$fileType = strtolower(pathinfo($target_file, PATHINFO_EXTENSION));
if ($fileType == "php") { $uploadOk = 0; }
```

The filter blocks one literal extension. It is bypassable by:

- alternative PHP extensions — `.phtml`, `.php5`, `.phar`
- case tricks, depending on how the web server resolves the handler
- double extensions — `shell.php.jpg`
- `null` byte tricks on older stacks

`basename()` strips the path but the filename itself is still attacker-chosen,
and uploads stay inside a web-readable directory.

**Fix:** allow-list a small set of extensions, verify the detected MIME type
(not the client-supplied one), store uploads outside the webroot with random
server-generated names, and never let the server execute anything from the
upload directory.

### 5. Arbitrary directory listing — CWE-22 / CWE-552

```php
// index.php:111-121
$dir = $_GET['dir'];
if (is_dir($dir)) {
    while (false !== ($file = readdir($dh))) { echo $file . "\n"; }
}
```

No validation, no allow-list. `?dir=/etc` or `?dir=../` enumerates any
directory the web-server user can read.

**Fix:** resolve against a fixed base directory and confirm the result is still
inside it — reject `..`, absolute paths, and symlinks — or drop directory
listing entirely.

### Also present, easy to miss

- **Plaintext password comparison.** Passwords are matched in SQL against
  cleartext values, so nothing in this app is hashed. A database dump discloses
  every password directly (CWE-256).
- **Session fixation.** `$_SESSION['user']` is set after login without
  `session_regenerate_id()`, so the session identifier is the same before and
  after authentication (CWE-384).
- **No CSRF protection.** Both forms are plain `POST` with no token (CWE-352).

## Not detectable by pattern matching

Vulnerability 5 has no line that looks suspicious in isolation. Nothing in a
regex sweep will flag `readdir()` — the flaw is the *absence* of validation
between `$_GET['dir']` and the call.

This is why the skill's workflow requires tracing input to sink before calling
anything a finding. A scanner that only pattern-matches will miss this, and an
agent that only pattern-matches will confidently tell you this file is clean.

## Verifying the scanner finds these

```bash
./scripts/scan.sh examples/vulnerable-app
./scripts/selftest.sh
```

Expected: SQL injection and hardcoded secrets and the XSS all get reported.
The directory listing will **not** — that's the lesson.

## Safe rewrite

Ask the skill to rebuild it securely:

```
Rebuild examples/vulnerable-app using the secure-by-design defaults from the
skill, and show me a diff against the original.
```

Or read the patterns yourself in
[`references/secure-by-design.md`](../../references/secure-by-design.md).

## License

MIT, same as the rest of this repository. These vulnerable patterns are provided
for defensive security education. If you deploy this app and someone breaks it,
that is a natural consequence of ignoring the warnings above.