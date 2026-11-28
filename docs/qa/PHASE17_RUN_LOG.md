# Phase 17 Run Log

Date: 29 November 2026. Release 17, version 0.1.0+17.
Repo: sunmughan/dharm-guru-shrinkhala, public.
Scope: master order sections 16 to 24. Phases 13, 14, 15 do not exist in the master order and were not invented.

## Code changes

1. `lib/core/input_validation.dart`: password minimum 8 to 6 (Firebase Auth minimum, matches existing screen behaviour). Email message aligned to the screen wording.
2. `lib/screens/auth_screen.dart`: validateEmail and validatePassword delegate to InputValidation. validatePasswordMatch kept local.
3. `lib/screens/admin_phase9_screens.dart`: SecurityAuditScreen audit logs moved from the `watchDocs` stream to `getDocsPaged`, 25 per page, Load more button, search covers loaded entries only with an on-screen note. Admin screens import validators from auth_screen.
4. `lib/services/firestore_service.dart`: new top-level `isTransientFirestoreError` (retries only unavailable, deadline-exceeded, aborted, internal, resource-exhausted; never permission-denied, not-found, invalid-argument, or non-Firebase errors), private `_retry` helper via BackoffRetry, wrapped 10 one-shot methods (logAudit, isAdmin, ensureAdminDoc, getUserProfile, getDocsPaged, getDoc, addDoc, saveDoc, deleteDoc, saveUserProfile). isAdminUser deliberately unwrapped (its Firestore work goes through isAdmin). Streams not retried.
5. `README.md`: canonical sample corrected (Meena to Kumbha, Krishna Dwitiya to Krishna Pratipada, Hasta to Uttara Phalguni, Surya in Meena 01°24′ to Surya in Kumbha 29°26′).
6. `pubspec.yaml`: version 0.1.0+16 to 0.1.0+17.

## Tests

1. New `test/firestore_retry_test.dart`: RET-10, RET-11, RET-12, RET-13.
2. `test/phase9_admin_test.dart`: new paging widget test (30 seeded entries, 25 first page, Load more shows all 30, button disappears). Fixed once during the run: `ensureVisible` before tapping the off-screen Load more button.
3. `test/input_validation_test.dart` VAL-03 updated (rejects 5, accepts 6).
4. Full suite: 410 passed, 0 failed, wall 1 minute 41 seconds.
5. Calculation subset (reference, astro, divisional): 48 passed, 0 failed, 23.8 seconds wall.
6. `flutter analyze`: clean, no issues.
7. Gate tools: crapper exit 0, dryer exit 0 (no duplicates), mutator scan exit 0 (0 mutation sites in the new harness JS, 3 sites in the generated iOS ephemeral file, untouched).

## Browser round 2 (section 16)

1. User web build: `flutter build web --release -t lib/main.dart --no-web-resources-cdn -o build/web-user`, served on 127.0.0.1:8321. Admin web build: `-t lib/main_admin.dart -o build/web-admin`, served on 127.0.0.1:8322. `--web-renderer` no longer exists in Flutter 3.50; `--no-web-resources-cdn` bundles CanvasKit locally instead.
2. Harness: `docs/qa/qa-harness/qa-run8-probe.js`, headless Chromium, viewports 1280x800 and 390x844. Firebase JS SDK and fonts served locally for the gstatic and font CDN URLs only.
3. User app: boots, onboarding renders both viewports, auth gate renders both viewports, invalid email and short password errors render live, valid-shape sign in reaches identitytoolkit and fails at the network with the app showing "No internet connection", create account and forgot password modes render. 0 pageerrors, 0 failed local assets. 9 passed, 0 failed, 19 blocked, 2 not tested.
4. Admin app: boots straight to the sign in gate, same validation results live. 0 pageerrors, 0 failed local assets. 8 passed, 0 failed, 20 blocked, 1 not tested. Notable: the admin app attempts Firestore Listen on boot even signed out; the attempts fail against the placeholder project id and the app does not crash.
5. All post sign in flows in both apps stay blocked on DF02 (web Firebase config placeholders, no web app registered, sandbox cannot reach Google APIs). No value was invented.

## Firebase attempts (section 16 gaps)

1. Firebase CLI is NOT logged in (`firebase projects:list`: "Failed to authenticate, have you run firebase login?"). Index deploy and Storage rules publish are BLOCKED on the owner Firebase login. Logged, not faked.
2. Emulator rules tests T01 to T12 attempted and BLOCKED: emulator v1.22.0 starts on 8080 and serves the root and hub endpoints, but the `:securityRules` PUT returns 503 "io exception" or times out, and the Firestore REST path stops responding. `@firebase/rules-unit-testing` 6.0.0 and `firebase` 11.9.1 were installed from the npm registry into `/tmp/dg-rules-test`. The static audit RULES-01 to RULES-08 passes and is the proven layer.
3. P0-1 confirmed by rule reading: `firebase/firestore.rules` line 41 allows any signed-in user to create their own admins document with role owner. Not fixed: the fix breaks the admin seed bootstrap and needs the owner decision.

## Reports written (section 19)

BASELINE_REPORT.md, FIREBASE_SECURITY_REPORT.md, LIBRARY_COMPATIBILITY_REPORT.md, ASTROLOGY_REFERENCE_VALIDATION.md, FIREBASE_INTEGRATION_REPORT.md, PDF_AND_PAYMENT_TEST_REPORT.md, PERFORMANCE_REPORT.md, REGRESSION_REPORT.md, FINAL_RELEASE_REPORT.md, FEATURE_COVERAGE_MATRIX.md, USER_APP_BROWSER_TEST_REPORT.md (round 2 appended), ADMIN_APP_BROWSER_TEST_REPORT.md (round 2 appended). ASTROLOGER_WORKFLOW_TEST_REPORT.md unchanged from Phase 16.

## Performance (section 19)

12 kundli plus 12 panchang in 78 ms cold (6.5 ms per case), 12 kundli in 1 ms memo cached. User main.dart.js 4,496,027 bytes, admin 3,266,143 bytes.

## CI and build (section 21)

Build commit: 66e6a3613c16cc0fb43b3f542b533001e3da85fa (Release 17, version 0.1.0+17).
CI run: 46193232197, SUCCESS. All 6 jobs green: analyze 1m35s, rules-gate 4s, build-apk 9m42s, build-web 1m55s, format 44s, build-ios 14m37s.
Docs follow-up commit: (this run log was updated in the follow-up commit; see git log).
APK SHA256s, verified firsthand with sha256sum plus apksigner (both signed with the permanent release key, CN=Dharm Guru Shrinkhala, O=Codeair Software Solutions, signer SHA-1 d91a02840dfef582d33e3e9c215a77d273d789a3):
- User app: com.codeair.dharm_guru_shrinkhala, versionCode 17, versionName 0.1.0, 65,016,697 bytes, SHA256 ecc5ad90251418f9f6098849bbc49ebe792371e39ada8f3ab71a514d8b4539dd, local copy ~/workspace/dharm-guru-release-17/user/app-user-release.apk.
- Admin app: com.codeair.dharm_guru_shrinkhala.admin, versionCode 17, versionName 0.1.0, 56,610,521 bytes, SHA256 48bca8cd741ca303857519a2563b9b6e7cb226be5b11d5262be82643fb7b7d09, local copy ~/workspace/dharm-guru-release-17/admin/app-admin-release.apk.
No APK was uploaded or shared anywhere. Links need the owner approval.

## Acceptance (section 23)

The full checklist with honest marks is in `docs/FINAL_IMPLEMENTATION_SUMMARY.md`. Items needing the owner (DF02 web config, P0-1 decision, index deploy, Storage publish) or a device (live install, notification delivery, payment) are marked NOT MET. Cloud Functions and Hindi copy are marked NOT APPLICABLE by owner order.

## Servers stopped

The local web servers on ports 8321 and 8322 and the Firestore emulator were stopped at the end of the run. No server was left running. No APK was uploaded or shared anywhere.
