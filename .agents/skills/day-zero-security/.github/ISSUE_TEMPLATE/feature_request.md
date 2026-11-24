name: Feature request
description: Suggest a new detection pattern, secure-by-design default, or agent integration
labels: ["enhancement", "needs triage"]
body:
  - type: markdown
    attributes:
      value: |
        New **detection rules** are the most valuable contribution here. The bar
        we hold: every pattern needs a CWE, a false-positive profile, and a test
        fixture. See the "Adding a new detection pattern" section of
        CONTRIBUTING.md in the repository root.

  - type: dropdown
    id: kind
    attributes:
      label: What kind of change is this?
      options:
        - New detection pattern for scripts/scan.sh
        - New vulnerability class in references/detection-patterns.md
        - New secure-by-design default or code snippet
        - Better agent integration / installation instructions
        - New language support
        - CI, tooling, or documentation improvement
        - Other
    validations:
      required: true

  - type: textarea
    id: problem
    attributes:
      label: What problem does this solve?
      description: Describe the situation where the skill gives bad or missing guidance today.
    validations:
      required: true

  - type: textarea
    id: proposal
    attributes:
      label: Proposed change
      description: What would you add or modify? Include the regex or prose if you have it.
    validations:
      required: true

  - type: input
    id: cwe
    attributes:
      label: CWE ID
      description: If applicable, e.g. CWE-89. For LLM findings, also the OWASP LLM ID (e.g. LLM01).
      placeholder: CWE-918

  - type: textarea
    id: fixture
    attributes:
      label: Suggested test fixture
      description: A minimal snippet that should be flagged, and one that should NOT be flagged. This is the part that makes a pattern usable.
      render: shell

  - type: textarea
    id: alternatives
    attributes:
      label: Alternatives considered