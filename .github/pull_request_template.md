## 📋 Summary of Changes

A concise description of what this PR accomplishes, including context and problem statement.

Fixes / Closes #(issue_number)

---

## 🎯 Target Branch
- [ ] This PR targets the **`dev`** branch (PRs targeting `main` will be closed).

---

## 🧪 Testing & Verification
- [ ] Backend tests run and pass: `cd BeatPilotAPI && php artisan test`
- [ ] Mobile tests run and pass (if applicable): `cd BeatPilot-App && flutter test`
- [ ] Tenant isolation verified (no cross-tenant leakage or bypassed scopes)
- [ ] No hardcoded secrets, API keys, or private tokens included

---

## 🔒 Security & Privacy Checklist
- [ ] Complies with DPDP Act 2023 data minimization and consent standards
- [ ] Input validation applied to all new endpoints
- [ ] Rate limiting / defensive headers respected
