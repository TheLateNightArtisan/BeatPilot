# Contributing to BeatPilot

Thank you for your interest in contributing to **BeatPilot**! This document explains our Git workflow, branching strategy, contribution guidelines, and how Pull Requests are reviewed and merged.

---

## 🌳 Branching Strategy

To keep the production codebase secure and stable while enabling community and team collaboration, the repository is structured into two core branches:

| Branch | Role | Access Policy | Default Branch? |
|---|---|---|:---:|
| **`dev`** | **Active Development** | Open to Pull Requests from contributors and forks. Reviewed by maintainer. | **YES (Default)** |
| **`main`** | **Production & Releases** | **Strictly locked**. Only repository owner can push or merge. Tagged with production releases. | NO (Protected) |

```
  [Contributor Fork]
         │
         ├── git checkout -b feature/new-order-filter dev
         │   (commits & tests)
         │
         ▼
  [Pull Request] ───► [dev branch] (Default)
                            │
                            ├── CI Checks Pass (BeatPilot CI)
                            ├── Maintainer Code Review & Approval
                            │
                            ▼
                     [dev branch merged]
                            │
                            ▼ (Milestone Release / QA Signoff)
                     [main branch] ───► Production Deploy & Play Store APK
                     (Owner Only, Tagged: v1.0.0)
```

---

## 🛠️ Step-by-Step Contribution Workflow

### 1. Fork and Clone
1. Fork the official BeatPilot repository to your GitHub account by clicking **Fork** at the top right of GitHub.
2. Clone your fork locally:
   ```bash
   git clone https://github.com/<your-username>/beatpilot.git
   cd beatpilot
   ```
3. Add the upstream repository:
   ```bash
   git remote add upstream https://github.com/beatpilot/beatpilot.git
   git fetch upstream
   ```

### 2. Create a Feature Branch
Always branch off the latest `dev` branch:
```bash
git checkout -b feature/your-feature-name upstream/dev
```
*Branch Naming Convention:*
- `feature/<name>` — New capabilities or UI screens
- `fix/<issue-name>` — Bug fixes or security patches
- `docs/<topic>` — Documentation improvements
- `refactor/<scope>` — Code reorganization without behavior changes

### 3. Implement Your Changes & Test
Make sure your changes adhere to project standards:
- **Backend (BeatPilotAPI):**
  - Run all feature and unit tests before opening a PR:
    ```bash
    cd BeatPilotAPI
    php artisan test
    ```
  - Follow PSR-12 and Laravel naming conventions.
  - Never bypass `BelongsToTenant` scoping or expose credentials in console commands.
- **Mobile (BeatPilot-App):**
  - Ensure all Dart code adheres to `flutter_lints`:
    ```bash
    cd BeatPilot-App
    flutter test
    ```
  - Maintain offline-first behavior using Drift and SQLCipher.

### 4. Commit and Push
Write clear, conventional commit messages:
```bash
git add .
git commit -m "feat(orders): add date range filter to booking history"
git push origin feature/your-feature-name
```

### 5. Submit a Pull Request
1. Open GitHub and navigate to your fork.
2. Click **Compare & pull request**.
3. **IMPORTANT:** Set the **base branch** to `dev` (NOT `main`):
   ```text
   base: dev  <---  compare: feature/your-feature-name
   ```
4. Fill in the Pull Request template describing the changes, tests added, and any relevant issue references.

---

## 🔍 Pull Request Review Process

1. **Automated CI:** The BeatPilot GitHub Actions CI will automatically run database migrations, seeders, and test suites across PHP 8.2 & 8.3.
2. **Review:** The repository maintainer will review your code for:
   - Tenant isolation and security standards.
   - DPDP Act and privacy compliance.
   - Code cleanliness and documentation.
3. **Approval & Merge:** Once approved, your PR will be squash-merged into `dev`.

---

## 🔐 Maintainer Guide: Setting Up Branch Protection on GitHub

To enforce this workflow on your GitHub repository:

1. **Set `dev` as the Default Branch:**
   - Go to **Settings > General > Default branch**.
   - Click the switch icon and select `dev`.
   - Click **Update** and confirm.
2. **Lock `main` (Production Branch):**
   - Go to **Settings > Branches > Add branch protection rule**.
   - Branch name pattern: `main`
   - Check:
     - [x] **Require a pull request before merging**
     - [x] **Require status checks to pass before merging** (`BeatPilot CI`)
     - [x] **Do not allow bypassing the above settings** (or allow only repository admins)
     - [x] **Restrict who can push to matching branches** -> Select only your account.
3. **Protect `dev` Branch:**
   - Add branch protection rule for `dev`.
   - Check:
     - [x] **Require a pull request before merging** (1 approval required).
     - [x] **Require status checks to pass before merging** (`BeatPilot CI`).

---

## 📜 Code of Conduct

Please be respectful, constructive, and collaborative in all discussions, issues, and code reviews.
