name: Bug report
description: Something in the skill, scanner, or documentation behaves incorrectly
labels: ["bug", "needs triage"]
body:
  - type: markdown
    attributes:
      value: |
        Thanks for the report. If you are reporting a vulnerability **in this
        repository**, use a private security advisory instead:
        **Security → Report a vulnerability**.

  - type: textarea
    id: what-happened
    attributes:
      label: What happened?
      description: What did you observe, and what did you expect instead?
      placeholder: |
        `./scripts/scan.sh examples/vulnerable-app` reported 0 hits for
        "Hardcoded secrets", but `index.php:9` contains `$db_pass = 'supersecret123';`
    validations:
      required: true

  - type: textarea
    id: reproduce
    attributes:
      label: Steps to reproduce
      value: |
        1.
        2.
        3.
    validations:
      required: true

  - type: dropdown
    id: category
    attributes:
      label: Which part is affected?
      options:
        - scripts/scan.sh (the scanner)
        - scripts/selftest.sh
        - SKILL.md (the workflow / instructions)
        - references/ (detection patterns, secure-by-design, report template)
        - docs/HOW-TO-USE.md or README.md
        - examples/ (fixtures)
        - CI workflow
        - Not sure
    validations:
      required: true

  - type: input
    id: version
    attributes:
      label: Version or commit
      placeholder: v1.2.0 or 6f2a1b9
      description: Run `git log -1 --oneline` in your clone.

  - type: input
    id: environment
    attributes:
      label: Environment
      description: OS, shell, and whether ripgrep is installed.
      placeholder: macOS 14.4, bash 3.2, ripgrep 14.1

  - type: dropdown
    id: engine
    attributes:
      label: Which engine did the scanner report using?
      options:
        - ripgrep
        - grep (fallback)
        - Not applicable

  - type: textarea
    id: output
    attributes:
      label: Relevant output
      description: Trim to the relevant section. **Redact any secret values.**
      render: shell

  - type: checkboxes
    id: checks
    attributes:
      label: Before submitting
      options:
        - label: I searched the existing issues for this
          required: true
        - label: I redacted secret values from the output above
          required: true
        - label: If this is a false positive in the scanner, I included the file, line, and why it is benign
          required: false