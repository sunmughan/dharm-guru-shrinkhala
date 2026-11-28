# Dharm Guru Shrinkhala Baseline Report

Date: 29 November 2026. Release 17, version 0.1.0+17.
Baseline: release 10, HEAD eb0c471, version 0.1.0+10, 28 November 2026.

## What the baseline was

Release 10 was the master order starting point. CI run 46043847890, all 3 jobs green, `flutter analyze` clean, 111 tests passing. Two release APKs only, no web build job, no web build artifact. Web Firebase options were placeholders. The user app had never rendered in a browser: the repo `web` directory held only the unbuilt template, `flutter_bootstrap.js` 404, blank page at both viewports.

Feature inventory at baseline: `docs/implementation/FEATURE_INVENTORY.md`, 19 user features, 9 admin features, 11 platform features. Counts: 19 WORKING, 7 PARTIALLY IMPLEMENTED, 0 BROKEN, 5 MISSING, 2 BLOCKED BY EXTERNAL CONFIGURATION. Full baseline detail lives in `docs/implementation/REPOSITORY_BASELINE.md`. This report does not repeat it; it records what changed between baseline and Release 17.

## What changed between baseline and Release 17

### Fixed since baseline

1. Divisional charts: MISSING at baseline, no code at all. Now implemented: `lib/services/divisional.dart`, `lib/services/calculation.dart`, `lib/models/kundli.dart`, chart screens in `lib/screens/screens.dart`. All 16 varga charts computed from real longitudes. Tests: `test/divisional_test.dart`. Browser proof is blocked on DF02, engine proof is in the test suite.
2. Numerology: MISSING at baseline, zero matches in lib and test. Now implemented: `lib/services/numerology.dart`, screens in `lib/screens/user_modules.dart` and `lib/screens/screens.dart`. Tests: `test/numerology_test.dart`.
3. PDF generation: MISSING at baseline, no package, no call. Now implemented: `pdf` 3.13.1 and `printing` 5.15.0 in pubspec.yaml, `lib/services/kundli_pdf.dart`, `lib/services/kundli_report.dart`, `lib/services/report_builder.dart`.
4. Web builds: no web build existed at baseline, CI had no web job. Now both entry points build locally (`flutter build web --release --no-web-resources-cdn`, user `-t lib/main.dart`, admin `-t lib/main_admin.dart`) and CI carries a build-web job in `.github/workflows/flutter-analyze.yml` plus `qa-web-build.yml`. Both apps render in a headless browser: onboarding and the auth gate pass live in round 2.
5. Place autocomplete: free text plus a local city list at baseline. Now implemented with the Google Maps Places API family: `lib/services/place_autocomplete.dart`, `lib/widgets/place_autocomplete_field.dart`. It behaves as a plain text field until the owner sets the GOOGLE_PLACES_API_KEY repo secret.
6. Firestore paging: `FirestoreService.getDocsPaged` added in Phase 12, proven on fake Firestore only at Release 16. In Release 17 it is wired into the admin SecurityAuditScreen audit logs, 25 entries per page with a Load more button, and proven by the widget test "Security audit loads audit entries 25 at a time".
7. Retry: `BackoffRetry` plus `isTransientFirestoreError` added in Phase 12, unwired at Release 16. In Release 17 it wraps 10 one-shot Firestore methods. Tests: `test/firestore_retry_test.dart` (RET-10 to RET-13).
8. Validation: `InputValidation` existed at Release 16 but was not wired into the auth screen, and its password minimum (8) differed from the screen (6). In Release 17 the minimum is 6, matching Firebase Auth, and `lib/screens/auth_screen.dart` delegates to it. The admin screens import the same validators. Proven live in the browser in round 2: both error messages render.
9. Storage rules file: no Storage rules file existed at baseline. `firebase/storage.rules` now exists as a draft, default deny, owner only writes, user own paths only, images under 5 MB. Not published. No app code calls Storage yet.
10. Firestore indexes: `firebase/firestore.indexes.json` with 6 indexes, wired in `firebase.json`. Repo only, not deployed. Deploy needs the owner Firebase login.

### Unchanged since baseline

1. Web Firebase config is still placeholders (`lib/firebase_options.dart`). DF02 persists. Authenticated browser flows stay blocked on it.
2. Cloud Functions: still none. No `functions/` directory, no dependency. This is the owner order, not a gap to fill without his word.
3. Hindi copy: still none. All copy is English. The owner never ordered Hindi copy.
4. Payment provider: still not decided. No purchase code, no webhook, no price. The premium gate works; the product behind it does not exist yet.
5. Admin seed admin@gmail.com / admin123: still in place. Removal needs secure owner provisioning proven working first, decision goes to the parent. The seed was the owner own Round 4 order.
6. FCM token: fetched, never stored against the user document. No push can be addressed to a user. Real device delivery is not proven.
7. App Check: still not configured. No dependency, no code, no console enforcement state.

### Security items carried from baseline

1. P0-1: any signed-in user can create their own `admins/{uid}` document with role owner. Rule `firebase/firestore.rules` line 41: `allow create: if request.auth != null && request.auth.uid == uid`. The emulator rules tests prove it: T05 fails against the shipped rules. See `docs/qa/FIREBASE_SECURITY_REPORT.md`. Fix needs the owner decision: the rule change breaks the admin seed bootstrap on fresh installs.
2. P0-2 (baseline wording): `ensureAdminDoc` writes role owner for any Google account that signs in through the admin app. Same root cause as P0-1, same decision needed.
3. The owner record for admin@gmail.com, uid XUdDmGwDGXMsxG883un42zEe7X72, role owner, exists live in the admins collection, console verified 28 Nov 2026 00:06 IST.

## Release 17 numbers

- Tests: 410 passing, 0 failing. Full suite wall time 1 minute 41 seconds on this VM.
- Analyze: `flutter analyze` clean, no issues.
- Gate tools: crapper exit 0, dryer exit 0 (no duplicates), mutator scan exit 0.
- Web builds: user `main.dart.js` 4,496,027 bytes, admin 3,266,143 bytes. Build directories 44 MB and 43 MB including the locally bundled CanvasKit.
- Calculation timing, measured 29 Nov 2026: 12 kundli plus 12 panchang in 78 ms cold (6.5 ms per case), 12 kundli in 1 ms memo cached.
- Browser round 2: user app 9 passed, 0 failed, 19 blocked, 2 not tested. Admin app 8 passed, 0 failed, 20 blocked, 1 not tested. Full detail in the two browser test reports.

## What is NOT proven at Release 17

1. No authenticated browser flow in either app. DF02 blocks all of it.
2. No live Firestore round trip. All Firestore proof is fake Firestore or the rules emulator.
3. No live device check. No APK installed on a phone in this release.
4. No index deploy, no Storage rules publish. Firebase CLI is not logged in.
5. No payment, no notification delivery, no App Check.
6. No live Google sign in, no live phone OTP.

## Baseline files

- `docs/implementation/REPOSITORY_BASELINE.md`
- `docs/implementation/FEATURE_INVENTORY.md`
- `docs/implementation/FIREBASE_SECURITY.md`
- `docs/implementation/ASTROLOGY_LIBRARY_EVALUATION.md`
- `docs/implementation/REFERENCE_VALIDATION_CASES.md`
- `docs/implementation/TIME_AND_LOCATION.md`
