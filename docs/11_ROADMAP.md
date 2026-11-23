# BeatBook: Roadmap and Estimates

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |

Estimates are indicative. They assume a small team (2 mobile or full-stack developers, 1 backend developer, 1 QA, part-time UI/UX) and will be re-baselined after the scope questions in 13_RISKS_AND_DECISIONS are answered. If one person builds everything, multiply the calendar time accordingly.

## Phases

| Phase | Name | Duration | Outcome |
|---|---|---|---|
| 0 | Setup and design | 1-2 weeks | Repositories, CI, environments, Firebase project, Stitch designs approved, API contract frozen for phase 1 |
| 1 | Foundation | 3-4 weeks | Auth, roles, tenancy, FY routing, master data (vendors, users, beats, areas, parties, products), admin web CRUD |
| 2 | Booking and offline sync | 4-5 weeks | Executive and Manager booking flow, local DB, outbox, sync engine, edit, cancel, conflicts, Sync Center |
| 3 | Admin, reports and notifications | 3-4 weeks | Admin web dashboard, admin app, manager dashboard, push notifications, summaries, exports |
| 4 | Hardening | 2-3 weeks | Offline edge cases, tenant isolation suite, load tests, security review, backups and restore, UAT |
| 5 | Pilot and release | 2 weeks | Pilot with 1-3 vendors, fixes, Play Store rollout, FY close tooling |

Total: roughly 15-20 weeks including phase 0 and the pilot.

## Milestones

| ID | Milestone | Target (relative) | Exit criteria |
|---|---|---|---|
| M0 | Design approved | Week 2 | Client signs off screens and flows |
| M1 | Foundation demo | Week 6 | Admin can create vendors, users and masters on web. Logins work per role. |
| M2 | Offline booking alpha | Week 11 | Executive books offline, syncs, edits and cancels. Admin sees bookings. |
| M3 | Feature complete | Week 15 | Dashboards, notifications, reports, manager features, FY switcher |
| M4 | Release candidate | Week 18 | All release gates in 08_TEST_PLAN pass, UAT done |
| M5 | Production pilot | Week 19-20 | Live with pilot vendors, monitoring stable |

## Dependencies on the client

| Item | Needed by |
|---|---|
| Answers to open questions OQ-01 to OQ-10 | Phase 0 |
| Sample vendors, beats, areas, parties and product lists | Phase 1 |
| Google Play developer account | Phase 4 |
| Domain and DNS access | Phase 0 |
| Pilot vendors and executives available for testing | Phase 4-5 |
| UAT participants and timely feedback | Phase 4 |

## Later phases (not in v1)

- Hindi and Gujarati UI
- iOS release
- Prices, discounts and invoicing
- GPS or visit check-in
- Executive-to-beat assignment
- Live dashboard over WebSockets (Cloudflare Worker or VPS)
- Order processing workflow beyond "processed"
- Parties bulk import enhancements, WhatsApp share templates
