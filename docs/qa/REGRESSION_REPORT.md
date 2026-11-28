# Regression Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Baseline for regression: Release 16, HEAD 7434392, 405 tests, CI green.

## Method

Full suite run before and after the Release 17 changes, same machine, same Flutter 3.50.0. Browser round 2 reruns the round 1 gate on the new build. No test was deleted. One test was changed (VAL-03, password minimum 8 to 6, matching the Release 17 rule change) and one widget test was fixed (the paging test needed `ensureVisible` before tapping a button below the viewport fold).

## Release 16 gaps closed in Release 17

| Gap at Release 16 | Fix | Retest |
| InputValidation not wired into the auth screen, password minimum differed (helper 8, screen 6) | Helper minimum changed to 6, `lib/screens/auth_screen.dart` validateEmail and validatePassword delegate to InputValidation, admin screens import the same validators | `test/input_validation_test.dart` VAL-03 passes (rejects 5, accepts 6). Browser round 2: both error messages render live in both apps. |
| BackoffRetry not wired into any Firestore call | `isTransientFirestoreError` plus a private `_retry` helper in `lib/services/firestore_service.dart`, wrapping 10 one-shot methods | `test/firestore_retry_test.dart` RET-10 to RET-13 pass. Full suite 410 pass. |
| getDocsPaged proven on fake Firestore only, no admin screen used it | SecurityAuditScreen audit logs converted from the `watchDocs` stream to `getDocsPaged`, 25 per page, Load more button | Widget test "Security audit loads audit entries 25 at a time" passes (30 seeded, 25 first page, Load more shows all 30, button disappears). |
| README sample wrong for the canonical birth | Meena to Kumbha, Krishna Dwitiya to Krishna Pratipada, Hasta to Uttara Phalguni, Surya in Meena 01°24′ to Surya in Kumbha 29°26′ | `test/reference_validation_test.dart` canonical case passes against Skyfield DE421; DE441 cross-check passes. |

## Defects found in Release 17 and fixed

| Defect | Found by | Root cause | Fix | Retest |
| DF-R17-01: new paging widget test failed, found fewer than 30 entries after Load more | Full suite run, 409 pass, 1 fail | The Load more button sits below 25 tiles, off the test viewport. `tester.tap` on an off-screen widget silently does nothing in flutter_test. | `await tester.ensureVisible(find.text('Load more'))` before the tap in `test/phase9_admin_test.dart`. Test code only, no app code changed. | Full suite rerun: 410 pass, 0 fail. |
| DF-R17-02: README sample contradicted the engine | Section 17 validation | The README sample was written from the design sample, not from the validated engine output. | README corrected to the engine values. Design docs flagged, not rewritten. | Reference validation tests pass. |

## Defects found and NOT fixed

| Defect | Found by | Root cause | Why not fixed | Next step |
| DF02: web Firebase config placeholders | Browser round 2 | No web app registered in the Firebase console | Owner console action only. Values must not be invented. | Owner registers a web app and replaces the placeholders. |
| P0-1: any signed-in user can create their own admins document as owner | Rules reading, emulator test file T05 | `firebase/firestore.rules` line 41 allows self-create | Fix breaks the admin seed bootstrap on fresh installs. Seed removal needs secure owner provisioning proven working and the owner decision. | Owner decision, then rule change plus seed removal plus republish. |
| DF01 (CI part): no web build artifact in CI | Round 1 | CI had no web job | Fixed at CI level in Release 16: build-web job exists. No artifact was downloaded in this release. | Next release downloads the CI web artifact and serves it. |

## Regression verdict

No regression found. The full suite went from 405 passing at Release 16 to 410 passing at Release 17 (4 new retry tests, 1 new paging test). `flutter analyze` stays clean. The gate tools stay green. The browser gate improved: round 1 had 0 passing user tests and a blank page; round 2 has 9 passing user tests and 8 passing admin tests, with the app rendering. Nothing that passed at Release 16 fails at Release 17.
