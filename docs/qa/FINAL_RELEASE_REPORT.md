# Final Release Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Repo: sunmughan/dharm-guru-shrinkhala, public. Local clone `~/workspace/dharm-guru-shrinkhala`.

## Release verdict

PARTIAL RELEASE. The code, the tests, the browser gate and the reports are complete for what this release set out to do. The product is NOT fully verified, because authenticated flows cannot run without the owner registering a web app in Firebase, and one P0 privilege escalation in the Firestore rules is confirmed and unfixed pending the owner decision. Nothing in this report calls the release complete.

## Numbers

| Measure | Result |
| Tests | 410 passing, 0 failing |
| Analyze | Clean, no issues |
| Gate tools | crapper 0, dryer 0, mutator scan 0 |
| Calculation validation | 12 reference cases pass (Skyfield DE421), DE441 cross-check passes |
| User app browser round 2 | 9 passed, 0 failed, 19 blocked, 2 not tested |
| Admin app browser round 2 | 8 passed, 0 failed, 20 blocked, 1 not tested |
| Rules static audit | RULES-01 to RULES-08 pass |
| Emulator rules tests | BLOCKED, 0 of 9 executed |
| Web builds | User and admin both build locally and render |
| CI | Run 46193232197, SUCCESS, all 6 jobs green (analyze, rules-gate, build-apk, build-web, format, build-ios) |

## Reports in this release

| File | Status |
| docs/qa/BASELINE_REPORT.md | New |
| docs/qa/FIREBASE_SECURITY_REPORT.md | New |
| docs/qa/LIBRARY_COMPATIBILITY_REPORT.md | New |
| docs/qa/ASTROLOGY_REFERENCE_VALIDATION.md | New |
| docs/qa/USER_APP_BROWSER_TEST_REPORT.md | Round 2 appended |
| docs/qa/ADMIN_APP_BROWSER_TEST_REPORT.md | Round 2 appended |
| docs/qa/ASTROLOGER_WORKFLOW_TEST_REPORT.md | Exists from Phase 16, unchanged |
| docs/qa/FIREBASE_INTEGRATION_REPORT.md | New |
| docs/qa/PDF_AND_PAYMENT_TEST_REPORT.md | New |
| docs/qa/PERFORMANCE_REPORT.md | New |
| docs/qa/REGRESSION_REPORT.md | New |
| docs/qa/FINAL_RELEASE_REPORT.md | This file |
| docs/qa/FEATURE_COVERAGE_MATRIX.md | New |
| docs/qa/PHASE17_RUN_LOG.md | New |
| docs/qa/screenshots/ | 18 new run8 screenshots |
| docs/qa/browser-logs/ | run8-user.txt, run8-admin.txt |
| docs/qa/test-results/ | Suite summary |
| docs/qa/qa-harness/qa-run8-probe.js | New harness |
| docs/FINAL_IMPLEMENTATION_SUMMARY.md | New |

## What Release 17 delivered

1. InputValidation wired into the auth screen, password minimum 6, both error messages proven live in the browser.
2. BackoffRetry wired into 10 Firestore methods with a transient-only predicate, proven by 4 new tests.
3. Audit log paging in the admin app, 25 per page, proven by a new widget test.
4. README canonical sample corrected to the validated engine values.
5. Browser round 2 on real compiled web builds of both apps: onboarding and the auth gate pass live at 1280 and 390, 0 JavaScript exceptions, 0 failed local assets.
6. Astrology validation documented against two independent ephemerides.
7. Firestore rules emulator tests attempted honestly and recorded as blocked with the exact failure modes.
8. All section 19 reports written. Coverage matrix mapping all 39 inventory entries.
9. Performance measured: 6.5 ms per kundli plus panchang cold, 1 ms warm for 12.

## What is NOT done

1. DF02: web Firebase config is placeholders. No authenticated browser flow in either app.
2. P0-1: any signed-in user can create their own admins document as owner. Confirmed, unfixed, needs the owner decision.
3. Indexes not deployed, Storage rules not published. Firebase CLI not logged in.
4. No live Firestore round trip, no live device check, no payment, no notification delivery, no App Check.
5. KYC has no dedicated admin screen (only a kycStatus label). In-app calling, call scheduling, call billing and call history do not exist. Hindi copy does not exist. Cloud Functions do not exist. All of these are owner decisions or later scope, not Release 17 gaps.

## Acceptance checklist (section 23)

The full checklist with honest marks lives in `docs/FINAL_IMPLEMENTATION_SUMMARY.md` section 12 and in `docs/qa/PHASE17_RUN_LOG.md`. Items that need the owner or a device are marked NOT MET, not passed. Cloud Functions and Hindi copy are marked NOT APPLICABLE by owner order, not as failures.
