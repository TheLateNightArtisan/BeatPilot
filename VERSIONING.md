# BeatPilot Versioning Strategy

This document outlines the versioning conventions for BeatPilot across the **`dev`** and **`main`** branches, mobile app builds, and backend APIs.

---

## 🏷️ Semantic Versioning Overview

BeatPilot follows [Semantic Versioning (SemVer 2.0.0)](https://semver.org/):

$$\text{v}\langle\text{MAJOR}\rangle.\langle\text{MINOR}\rangle.\langle\text{PATCH}\rangle$$

- **MAJOR:** Breaking API changes, backward-incompatible sync payload updates, or major schema migrations requiring downtime.
- **MINOR:** New backward-compatible features, new API endpoints, or non-breaking UI enhancements.
- **PATCH:** Backward-compatible bug fixes, performance optimizations, or security patches.

---

## 🌿 Branch-Specific Versioning

### 1. `dev` Branch (Pre-release & Iteration)
- The `dev` branch represents the bleeding-edge state of BeatPilot.
- As new PRs are merged into `dev`, intermediate builds or staging tags may follow pre-release suffixes:
  ```text
  v1.1.0-dev.1
  v1.1.0-dev.2
  v1.1.0-rc.1 (Release Candidate)
  ```
- Staging APKs distributed to internal testers via Firebase App Distribution should be built from `dev`.

### 2. `main` Branch (Production Releases)
- The `main` branch contains strictly vetted, production-grade code.
- Merges from `dev` to `main` correspond to official release milestones and are annotated with signed Git tags:
  ```bash
  git checkout main
  git merge --no-ff dev -m "release: v1.0.0 production rollout"
  git tag -a v1.0.0 -m "Release v1.0.0: Initial enterprise release"
  git push origin main --tags
  ```
- Every production deployment on your live server uses code checked out from a release tag on `main`.

---

## 📱 Mobile App (Flutter / Android) Versioning

The Flutter app version is declared in [`BeatPilot-App/pubspec.yaml`](file:///opt/homebrew/var/www/beatbook/BeatPilot-App/pubspec.yaml):

```yaml
version: 1.0.0+1
```

- **Version Name (`1.0.0`):** The human-readable string displayed to users in the app settings and on Google Play. Matches the Git release tag.
- **Version Code (`1`):** An integer that **must increment with every single build** uploaded to the Google Play Console or Firebase App Distribution (e.g. `+1`, `+2`, `+3`).

---

## 🌐 Backend API Versioning & Enforcement

1. **URL Prefixing:**
   - All client-server endpoints are versioned under `/api/v1/`.
2. **Minimum App Version Guard:**
   - The backend enforces minimum supported mobile clients via the `MIN_APP_VERSION` key in `.env`:
     ```env
     MIN_APP_VERSION=1.0.0
     ```
   - If an executive opens an outdated APK below this threshold, the server instructs the app to prompt for a mandatory update before syncing.
