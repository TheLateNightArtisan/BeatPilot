# BeatBook: Scope of Work, Assumptions and Dependencies

This is a working template to agree scope with the client. It is not a legal contract. Have a qualified adviser review contractual terms (payments, IP, liability, data protection) before signing.

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |

## 1. In scope (v1)

1. Android mobile app for Admin, Manager and Executive, with full offline booking and automatic sync.
2. Web admin panel for Admin and Super Admin.
3. Multi-vendor (multi-tenant) setup for about 70 vendors and 200+ executives, with isolated data.
4. Master data: vendors, users, beats, areas, parties, products.
5. Booking create, edit, cancel (with reason), process and reopen.
6. Admin push notifications for new bookings and cancellations, plus an in-app notification list.
7. Dashboards: today's bookings, top-selling products, bookings by vendor, beat, area and executive.
8. Exports to Excel and PDF, and sharing from the app.
9. Financial-year databases with an FY switcher and read-only past years.
10. Daily off-site backups, monitoring and a documented year-end close procedure.
11. Documentation pack (this folder), and handover of source code and accounts.
12. Training material for admins and managers (short guide and video or live session).

## 2. Out of scope (v1)

- Prices, discounts, taxes, invoicing, payments.
- Stock or inventory, dispatch and delivery tracking.
- iOS app.
- Hindi and Gujarati interface (built localisation-ready).
- GPS capture, route tracking, geofencing.
- Customer-facing app or portal.
- Integrations with accounting or ERP systems.
- Data migration from legacy systems (unless agreed separately).
- On-site training and device procurement.

## 3. Deliverables

| Deliverable | Format |
|---|---|
| Source code (backend, web, app) | Git repository |
| Android app | Signed release in Google Play |
| Documentation pack | This folder (Markdown, exportable to PDF) |
| Deployed production and staging environments | Hostinger, with credentials handed over |
| Test evidence | Test plan results, UAT sign-off |
| Backup and restore runbook | 10_BACKUP_RETENTION |

## 4. Acceptance

- Acceptance per milestone (M0 to M5 in 11_ROADMAP) against the release gates in 08_TEST_PLAN and the UAT checklist.
- The client has a fixed review window (for example 5 working days) per milestone. No response means acceptance of that milestone.
- Defects against agreed requirements are fixed at no extra cost during a warranty period (to be agreed, for example 30-60 days after go-live).

## 5. Assumptions

| ID | Assumption |
|---|---|
| S-01 | Requirements are as stated in 01_PRD and its assumptions section. |
| S-02 | One client organisation. About 70 vendors and 200 executives at launch. |
| S-03 | Production runs on the existing Hostinger Premium plan until growth or limits require a VPS. Hosting costs beyond the current plan are agreed separately. |
| S-04 | Internet is available at least occasionally for each executive, and executives sync at least every few days. |
| S-05 | The client supplies accurate master data (or a spreadsheet) for import. |
| S-06 | Retention of three financial years is acceptable, to be confirmed in writing. |
| S-07 | Third-party free tiers (Firebase Cloud Messaging, Sentry) remain available on current terms. |
| S-08 | The client has the right to use the vendors' and parties' data in this system. |

## 6. Client responsibilities and dependencies

- Timely answers to open questions (13_RISKS_AND_DECISIONS section 2).
- A named decision-maker and a reviewer for each milestone.
- Google Play developer account, domain and DNS access.
- Pilot vendors, executives and managers for testing.
- Training of vendor staff and device availability.
- Legal review of privacy, data retention and terms of use for the app.

## 7. Change requests

1. A change request is written (what, why, urgency).
2. The developer returns an impact note: effort, cost, schedule, risks.
3. Work starts only after written approval.
4. Approved changes are logged as decisions and update the PRD and roadmap.

## 8. Support and maintenance (to be agreed)

| Item | Proposal |
|---|---|
| Warranty | Bug fixes for 30-60 days after go-live |
| Support hours | Working hours, with a stated response time per severity |
| Severity targets | Critical: same day. High: 1-2 working days. Medium and low: scheduled. |
| Hosting and backups | Managed by the developer under a monthly fee, or handed to the client with a runbook |
| Updates | OS, framework and dependency updates quarterly |
| FY close | Performed once a year by the developer, with admin sign-off |

## 9. Hosting and cost items to discuss

| Item | Notes |
|---|---|
| Hostinger plan | Existing plan, renewal cost |
| VPS upgrade | When vendors reach about 30-40 or limits are hit. Roughly a small monthly cost in a Mumbai region. |
| Off-site backup storage | Small monthly cost |
| Google Play registration | One-time fee, client account |
| Domain and SSL | Annual |
| Firebase, Sentry | Free tiers at launch |
| Optional Cloudflare realtime | Free tier has daily limits, paid plan has a small monthly minimum |

Check current prices when quoting, because provider pricing changes.

## 10. Intellectual property and confidentiality

To be agreed and written in the contract: ownership of source code and designs, licences for third-party components, confidentiality of vendor and party data, and handover of credentials.
